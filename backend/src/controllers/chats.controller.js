const prisma = require('../config/db');
const notif = require('../services/notification.service');
const { logAction } = require('../services/admin-log.service');
const { emitToGroup, getOnlineUserIds } = require('../realtime/io');

function isAdminUser(user) {
  return user.role === 'ADMIN' || user.role === 'SUPER_ADMIN';
}

// Shape a message for the client, resolving the author's display name.
function publicMessage(m) {
  return {
    id: m.id,
    groupId: m.groupId,
    body: m.body,
    attachmentUrl: m.attachmentUrl || null,
    attachmentType: m.attachmentType || null,
    attachmentName: m.attachmentName || null,
    createdAt: m.createdAt,
    author: m.author
      ? {
          id: m.author.id,
          name: m.author.member?.fullNameAr || m.author.email,
          photoUrl: m.author.member?.photoUrl || null,
        }
      : null,
  };
}

const authorInclude = {
  author: {
    select: {
      id: true,
      email: true,
      member: { select: { fullNameAr: true, photoUrl: true } },
    },
  },
};

// Include used when listing the viewer's groups: members count, the viewer's
// own membership (for lastReadAt / isAdmin) and the latest message preview.
function groupInclude(viewerId) {
  return {
    _count: { select: { members: true } },
    members: {
      where: { userId: viewerId },
      select: { lastReadAt: true, isAdmin: true },
    },
    messages: {
      orderBy: { createdAt: 'desc' },
      take: 1,
      select: { body: true, createdAt: true },
    },
  };
}

function publicGroup(g, viewerId, unreadCount = 0) {
  const mine = g.members && g.members[0];
  const last = g.messages && g.messages[0];
  const lastAt = last ? last.createdAt : null;
  return {
    id: g.id,
    name: g.name,
    description: g.description,
    photoUrl: g.photoUrl,
    membersCount: g._count ? g._count.members : undefined,
    isGroupAdmin: (mine && mine.isAdmin) || false,
    lastMessage: last ? { body: last.body, createdAt: last.createdAt } : null,
    lastMessageAt: lastAt || g.createdAt,
    unreadCount,
    hasUnread: unreadCount > 0,
    createdAt: g.createdAt,
  };
}

// Resolve a list of Member ids (from the directory) to their User ids.
async function memberIdsToUserIds(ids) {
  if (!ids.length) return [];
  const members = await prisma.member.findMany({
    where: { id: { in: ids } },
    select: { userId: true },
  });
  return members.map((m) => m.userId);
}

function cleanIds(raw) {
  return Array.isArray(raw)
    ? [...new Set(raw.filter((x) => typeof x === 'string' && x))]
    : [];
}

// GET /api/chats/groups — groups the current user belongs to (with unread counts).
async function listGroups(req, res) {
  const groups = await prisma.chatGroup.findMany({
    where: { members: { some: { userId: req.user.sub } } },
    include: groupInclude(req.user.sub),
  });
  const items = await Promise.all(
    groups.map(async (g) => {
      const mine = g.members && g.members[0];
      const lastReadAt = mine ? mine.lastReadAt : null;
      const unreadCount = await prisma.chatMessage.count({
        where: {
          groupId: g.id,
          authorId: { not: req.user.sub },
          ...(lastReadAt ? { createdAt: { gt: lastReadAt } } : {}),
        },
      });
      return publicGroup(g, req.user.sub, unreadCount);
    }),
  );
  items.sort((a, b) => new Date(b.lastMessageAt) - new Date(a.lastMessageAt));
  res.json({ items });
}

// GET /api/chats/groups/:id — group details + members list.
async function getGroup(req, res) {
  const group = await prisma.chatGroup.findUnique({
    where: { id: req.params.id },
    include: {
      members: {
        include: {
          user: {
            select: {
              id: true,
              email: true,
              lastSeenAt: true,
              member: { select: { fullNameAr: true, photoUrl: true } },
            },
          },
        },
      },
    },
  });
  if (!group) return res.status(404).json({ error: 'not_found' });

  const mine = group.members.find((m) => m.userId === req.user.sub);
  if (!mine && !isAdminUser(req.user)) {
    return res.status(403).json({ error: 'forbidden' });
  }

  const onlineIds = new Set(getOnlineUserIds());
  res.json({
    group: {
      id: group.id,
      name: group.name,
      description: group.description,
      photoUrl: group.photoUrl,
      isGroupAdmin: (mine && mine.isAdmin) || isAdminUser(req.user),
      members: group.members.map((m) => ({
        userId: m.userId,
        isAdmin: m.isAdmin,
        name: (m.user && (m.user.member?.fullNameAr || m.user.email)) || '—',
        photoUrl: (m.user && m.user.member?.photoUrl) || null,
        lastReadAt: m.lastReadAt,
        online: onlineIds.has(m.userId),
        lastSeenAt: m.user ? m.user.lastSeenAt : null,
      })),
      createdAt: group.createdAt,
    },
  });
}

// POST /api/chats/groups — create a group (admin). Body: { name, description?, memberIds[] }
async function createGroup(req, res) {
  const { name, description } = req.body;
  if (!name || typeof name !== 'string' || !name.trim()) {
    return res.status(400).json({ error: 'name_required' });
  }
  const ids = cleanIds(req.body.memberIds);
  const userIds = (await memberIdsToUserIds(ids)).filter((id) => id !== req.user.sub);

  const group = await prisma.chatGroup.create({
    data: {
      name: name.trim(),
      description: description ? String(description).trim() : null,
      createdById: req.user.sub,
      members: {
        create: [
          { userId: req.user.sub, isAdmin: true },
          ...userIds.map((userId) => ({ userId })),
        ],
      },
    },
    include: groupInclude(req.user.sub),
  });

  logAction(req.user.sub, 'CREATE_CHAT_GROUP', group.id, {
    name: group.name,
    members: userIds.length,
  });
  notif
    .notifyGroupMembers(group.id, {
      title: 'مجموعة جديدة',
      body: `تمت إضافتك إلى مجموعة "${group.name}"`,
      data: { type: 'CHAT_GROUP_ADDED', groupId: group.id },
      excludeUserId: req.user.sub,
    })
    .catch(() => {});

  res.status(201).json({ group: publicGroup(group, req.user.sub) });
}

// PATCH /api/chats/groups/:id — update name/description/photo (admin).
async function updateGroup(req, res) {
  const data = {};
  if ('name' in req.body && req.body.name && req.body.name.trim()) {
    data.name = req.body.name.trim();
  }
  if ('description' in req.body) {
    data.description = req.body.description ? String(req.body.description).trim() : null;
  }
  if ('photoUrl' in req.body) data.photoUrl = req.body.photoUrl || null;

  const group = await prisma.chatGroup.update({
    where: { id: req.params.id },
    data,
    include: groupInclude(req.user.sub),
  });
  logAction(req.user.sub, 'UPDATE_CHAT_GROUP', group.id, {});
  res.json({ group: publicGroup(group, req.user.sub) });
}

// DELETE /api/chats/groups/:id — delete group (admin). Cascades members + messages.
async function deleteGroup(req, res) {
  await prisma.chatGroup.delete({ where: { id: req.params.id } });
  logAction(req.user.sub, 'DELETE_CHAT_GROUP', req.params.id, {});
  res.json({ ok: true });
}

// POST /api/chats/groups/:id/members — add members (admin). Body: { memberIds[] }
async function addMembers(req, res) {
  const groupId = req.params.id;
  const ids = cleanIds(req.body.memberIds);
  if (!ids.length) return res.status(400).json({ error: 'member_ids_required' });

  const userIds = await memberIdsToUserIds(ids);
  await prisma.chatGroupMember.createMany({
    data: userIds.map((userId) => ({ groupId, userId })),
    skipDuplicates: true,
  });

  logAction(req.user.sub, 'ADD_CHAT_MEMBERS', groupId, { count: userIds.length });
  notif
    .notifyGroupMembers(groupId, {
      title: 'مجموعة محادثة',
      body: 'تمت إضافتك إلى مجموعة محادثة',
      data: { type: 'CHAT_GROUP_ADDED', groupId },
      excludeUserId: req.user.sub,
    })
    .catch(() => {});

  res.json({ ok: true, added: userIds.length });
}

// DELETE /api/chats/groups/:id/members/:userId — remove a member (admin).
async function removeMember(req, res) {
  const { id: groupId, userId } = req.params;
  await prisma.chatGroupMember.deleteMany({ where: { groupId, userId } });
  logAction(req.user.sub, 'REMOVE_CHAT_MEMBER', groupId, { userId });
  res.json({ ok: true });
}

// GET /api/chats/groups/:id/messages?before=<iso>&limit=<n> — chronological messages.
async function listMessages(req, res) {
  const groupId = req.params.id;
  const mine = await prisma.chatGroupMember.findUnique({
    where: { groupId_userId: { groupId, userId: req.user.sub } },
  });
  if (!mine && !isAdminUser(req.user)) {
    return res.status(403).json({ error: 'forbidden' });
  }

  const limit = Math.min(Math.max(parseInt(req.query.limit || '30', 10), 1), 100);
  const where = { groupId };
  if (req.query.before) {
    const d = new Date(req.query.before);
    if (!isNaN(d.getTime())) where.createdAt = { lt: d };
  }

  const messages = await prisma.chatMessage.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    take: limit,
    include: authorInclude,
  });
  const hasMore = messages.length === limit;
  res.json({ items: messages.reverse().map(publicMessage), hasMore });
}

// POST /api/chats/groups/:id/messages — send a message (group member). Body: { body }
async function sendMessage(req, res) {
  const groupId = req.params.id;
  const body =
    typeof req.body.body === 'string' ? req.body.body.trim() : '';
  const attachmentUrl = req.body.attachmentUrl || null;
  const attachmentType = req.body.attachmentType || null;
  const attachmentName = req.body.attachmentName || null;
  if (!body && !attachmentUrl) {
    return res.status(400).json({ error: 'body_or_attachment_required' });
  }

  const mine = await prisma.chatGroupMember.findUnique({
    where: { groupId_userId: { groupId, userId: req.user.sub } },
  });
  if (!mine) return res.status(403).json({ error: 'forbidden' });

  const message = await prisma.chatMessage.create({
    data: {
      groupId,
      authorId: req.user.sub,
      body,
      attachmentUrl,
      attachmentType,
      attachmentName,
    },
    include: authorInclude,
  });
  const pub = publicMessage(message);

  // Real-time broadcast to everyone in the group room.
  emitToGroup(groupId, 'message:new', pub);

  // Sender has implicitly read up to their own message.
  prisma.chatGroupMember
    .update({
      where: { groupId_userId: { groupId, userId: req.user.sub } },
      data: { lastReadAt: new Date() },
    })
    .catch(() => {});

  // Push notification to the other members.
  const preview = attachmentUrl
    ? attachmentType === 'pdf'
      ? '📄 ملف'
      : '📷 صورة'
    : body;
  prisma.chatGroup
    .findUnique({ where: { id: groupId }, select: { name: true } })
    .then((g) =>
      notif.notifyGroupMembers(groupId, {
        title: g ? g.name : 'رسالة جديدة',
        body: `${pub.author ? pub.author.name + ': ' : ''}${preview}`.slice(0, 120),
        data: { type: 'CHAT_MESSAGE', groupId },
        excludeUserId: req.user.sub,
      }),
    )
    .catch(() => {});

  res.status(201).json({ message: pub });
}

// POST /api/chats/groups/:id/read — mark the group as read for the current user.
async function markRead(req, res) {
  const now = new Date();
  await prisma.chatGroupMember.updateMany({
    where: { groupId: req.params.id, userId: req.user.sub },
    data: { lastReadAt: now },
  });
  // Relay over the socket too — otherwise reads that happen while the
  // reader's socket is still connecting never reach the other members
  // (ticks / message-info stay stale until they re-open the screen).
  emitToGroup(req.params.id, 'group:read', {
    groupId: req.params.id,
    userId: req.user.sub,
    lastReadAt: now.toISOString(),
  });
  res.json({ ok: true });
}

// POST /api/chats/upload — store an image/PDF attachment and return its URL.
// The upload + magic-byte middleware set req.file and req.fileKind.
async function uploadFile(req, res) {
  if (!req.file) return res.status(400).json({ error: 'no_file' });
  res.json({
    url: `/api/files/${req.file.filename}`,
    type: req.fileKind || 'image',
    name: req.file.originalname || req.file.filename,
  });
}

module.exports = {
  listGroups,
  getGroup,
  createGroup,
  updateGroup,
  deleteGroup,
  addMembers,
  removeMember,
  listMessages,
  sendMessage,
  markRead,
  uploadFile,
};
