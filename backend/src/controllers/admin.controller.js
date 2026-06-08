const bcrypt = require('bcryptjs');
const prisma = require('../config/db');
const notif = require('../services/notification.service');
const tokens = require('../services/tokens.service');

async function logAction(adminId, action, targetId, details) {
  await prisma.adminLog.create({
    data: { adminId, action, targetId: targetId || null, details: details || null },
  });
}

const ROLE_RANK = { MEMBER: 0, ADMIN: 1, SUPER_ADMIN: 2 };

// Prevent admin from acting on a higher-or-equal-rank admin
async function requireRankAbove(req, res, targetId) {
  const target = await prisma.user.findUnique({ where: { id: targetId } });
  if (!target) {
    res.status(404).json({ error: 'not_found' });
    return null;
  }
  const actorRank = ROLE_RANK[req.user.role] ?? 0;
  const targetRank = ROLE_RANK[target.role] ?? 0;
  if (targetId === req.user.sub) {
    res.status(400).json({ error: 'cannot_act_on_self' });
    return null;
  }
  if (targetRank >= actorRank) {
    res.status(403).json({ error: 'insufficient_rank' });
    return null;
  }
  return target;
}

async function allLogs(req, res) {
  const limit = Math.min(parseInt(req.query.limit, 10) || 30, 100);
  const cursor = req.query.cursor || null;
  const logs = await prisma.adminLog.findMany({
    take: limit,
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    include: {
      admin: {
        select: { id: true, member: { select: { fullNameAr: true } } },
      },
    },
    orderBy: { createdAt: 'desc' },
  });

  // Fetch target member names for logs that point at a user.
  const targetIds = logs
    .map((l) => l.targetId)
    .filter((id) => !!id);
  let targetMap = {};
  if (targetIds.length > 0) {
    const targets = await prisma.user.findMany({
      where: { id: { in: targetIds } },
      include: { member: { select: { fullNameAr: true } } },
    });
    targetMap = Object.fromEntries(
      targets.map((t) => [t.id, t.member?.fullNameAr || null])
    );
  }

  const items = logs.map((l) => {
    // Prefer live name (current name), fall back to snapshot stored at
    // log creation time (needed when the user was later deleted).
    const liveName = l.targetId ? targetMap[l.targetId] || null : null;
    const snapName = (l.details && l.details.name) || null;
    return {
      id: l.id,
      action: l.action,
      details: l.details,
      createdAt: l.createdAt,
      adminId: l.adminId,
      adminName: l.admin?.member?.fullNameAr || null,
      targetId: l.targetId,
      targetName: liveName || snapName,
    };
  });

  const nextCursor =
    items.length === limit ? items[items.length - 1].id : null;
  res.json({ items, nextCursor });
}

async function memberLogs(req, res) {
  const { id } = req.params;
  // Resolve the user id - we may be given a member id or a user id
  const member = await prisma.member.findUnique({
    where: { id },
    select: { userId: true },
  });
  const userId = member?.userId || id;
  const logs = await prisma.adminLog.findMany({
    where: { targetId: userId },
    include: {
      admin: {
        select: { id: true, member: { select: { fullNameAr: true } } },
      },
    },
    orderBy: { createdAt: 'desc' },
    take: 50,
  });
  const items = logs.map((l) => ({
    id: l.id,
    action: l.action,
    details: l.details,
    createdAt: l.createdAt,
    adminId: l.adminId,
    adminName: l.admin?.member?.fullNameAr || null,
  }));
  res.json({ items });
}

async function pendingList(req, res) {
  const items = await prisma.user.findMany({
    where: { status: 'PENDING' },
    include: { member: true },
    orderBy: { createdAt: 'asc' },
  });
  res.json({ items });
}

async function suspendedList(req, res) {
  const items = await prisma.user.findMany({
    where: { status: 'SUSPENDED' },
    include: { member: true },
    orderBy: { createdAt: 'desc' },
  });
  res.json({ items });
}

async function approve(req, res) {
  const { id } = req.params;
  const target = await prisma.user.findUnique({
    where: { id },
    include: { member: { select: { fullNameAr: true } } },
  });
  if (!target) return res.status(404).json({ error: 'not_found' });
  const user = await prisma.user.update({
    where: { id },
    data: { status: 'APPROVED', rejectionReason: null },
  });
  await logAction(req.user.sub, 'APPROVE_MEMBER', id, {
    name: target.member?.fullNameAr || null,
  });
  notif.notifyUser(id, {
    title: 'تم قبول طلبك',
    body: 'مرحبًا بك في دليل أعضاء نادي القضاة',
    data: { type: 'APPROVAL' },
  }).catch(() => {});
  res.json({ user: { id: user.id, status: user.status } });
}

async function reject(req, res) {
  const { id } = req.params;
  const target = await prisma.user.findUnique({
    where: { id },
    include: { member: { select: { fullNameAr: true } } },
  });
  if (!target) return res.status(404).json({ error: 'not_found' });
  const reason = req.body?.reason || null;
  await prisma.user.update({
    where: { id },
    data: { status: 'REJECTED', rejectionReason: reason },
  });
  await logAction(req.user.sub, 'REJECT_MEMBER', id, {
    reason,
    name: target.member?.fullNameAr || null,
  });
  notif.notifyUser(id, {
    title: 'لم يتم قبول الطلب',
    body: reason || 'يرجى التواصل مع إدارة النادي',
    data: { type: 'REJECTION' },
  }).catch(() => {});
  res.json({ ok: true });
}

async function suspend(req, res) {
  const { id } = req.params;
  const ok = await requireRankAbove(req, res, id);
  if (!ok) return;
  const targetMember = await prisma.member.findFirst({
    where: { userId: id },
    select: { fullNameAr: true },
  });
  await prisma.user.update({ where: { id }, data: { status: 'SUSPENDED' } });
  await logAction(req.user.sub, 'SUSPEND_MEMBER', id, {
    name: targetMember?.fullNameAr || null,
  });
  notif.notifyUser(id, {
    title: 'تم تعليق حسابك',
    body: 'تم تعليق حسابك من إدارة النادي. تواصل مع الإدارة للمزيد من التفاصيل.',
    data: { type: 'SUSPENDED' },
  }).catch(() => {});
  res.json({ ok: true });
}

async function reactivate(req, res) {
  const { id } = req.params;
  const ok = await requireRankAbove(req, res, id);
  if (!ok) return;
  const targetMember = await prisma.member.findFirst({
    where: { userId: id },
    select: { fullNameAr: true },
  });
  await prisma.user.update({ where: { id }, data: { status: 'APPROVED' } });
  await logAction(req.user.sub, 'REACTIVATE_MEMBER', id, {
    name: targetMember?.fullNameAr || null,
  });
  notif.notifyUser(id, {
    title: 'تم إعادة تفعيل حسابك',
    body: 'مرحبًا بك مجددًا، يمكنك الآن استخدام التطبيق.',
    data: { type: 'REACTIVATED' },
  }).catch(() => {});
  res.json({ ok: true });
}

async function updateMember(req, res) {
  const { id } = req.params;
  const editable = [
    'fullNameAr', 'fullNameEn', 'judicialRank', 'currentCourt',
    'mobile', 'secondaryMobile', 'homePhone', 'whatsapp', 'emailSecondary',
    'address', 'correspondenceAddress', 'governorate', 'specialization', 'currentPosition',
    'workPlace', 'accountingUnit',
  ];
  const data = {};
  for (const k of editable) if (k in req.body) data[k] = req.body[k];
  if (req.body.birthDate) data.birthDate = new Date(req.body.birthDate);
  if (req.body.appointmentDate) data.appointmentDate = new Date(req.body.appointmentDate);

  const member = await prisma.member.update({ where: { id }, data });
  await logAction(req.user.sub, 'UPDATE_MEMBER', member.userId, {
    ...data,
    name: member.fullNameAr,
  });
  res.json({ member });
}

async function deleteMember(req, res) {
  const { id } = req.params;
  const member = await prisma.member.findUnique({ where: { id } });
  if (!member) return res.status(404).json({ error: 'not_found' });
  const ok = await requireRankAbove(req, res, member.userId);
  if (!ok) return;
  await prisma.user.delete({ where: { id: member.userId } });
  await logAction(req.user.sub, 'DELETE_MEMBER', member.userId, {
    name: member.fullNameAr,
  });
  res.json({ ok: true });
}

async function broadcast(req, res) {
  const { title, body, data } = req.body;
  const result = await notif.broadcast({ title, body, data });
  await logAction(req.user.sub, 'BROADCAST_NOTIFICATION', null, { title, ...result });
  res.json({ ok: true, ...result });
}

async function stats(req, res) {
  const now = new Date();
  const thirtyDaysAgo = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);

  const [
    totalApproved,
    totalPending,
    totalSuspended,
    totalRejected,
    totalAdmins,
    newsCount,
    contractsCount,
    upcomingEventsCount,
    openSuggestions,
    totalSuggestions,
    newMembers30d,
    membersByGov,
    membersByRank,
  ] = await Promise.all([
    prisma.user.count({ where: { status: 'APPROVED', role: 'MEMBER' } }),
    prisma.user.count({ where: { status: 'PENDING' } }),
    prisma.user.count({ where: { status: 'SUSPENDED' } }),
    prisma.user.count({ where: { status: 'REJECTED' } }),
    prisma.user.count({ where: { role: { in: ['ADMIN', 'SUPER_ADMIN'] } } }),
    prisma.news.count({ where: { isPublished: true } }),
    prisma.contract.count(),
    prisma.event.count({ where: { startsAt: { gte: now } } }),
    prisma.suggestion.count({ where: { status: 'OPEN' } }),
    prisma.suggestion.count(),
    prisma.user.count({
      where: {
        status: 'APPROVED',
        role: 'MEMBER',
        createdAt: { gte: thirtyDaysAgo },
      },
    }),
    prisma.member.groupBy({
      by: ['governorate'],
      _count: { _all: true },
      where: { user: { status: 'APPROVED' }, governorate: { not: null } },
    }),
    prisma.member.groupBy({
      by: ['judicialRank'],
      _count: { _all: true },
      where: { user: { status: 'APPROVED' } },
    }),
  ]);

  res.json({
    members: {
      approved: totalApproved,
      pending: totalPending,
      suspended: totalSuspended,
      rejected: totalRejected,
      admins: totalAdmins,
      newLast30Days: newMembers30d,
    },
    content: {
      news: newsCount,
      contracts: contractsCount,
      upcomingEvents: upcomingEventsCount,
    },
    suggestions: {
      open: openSuggestions,
      total: totalSuggestions,
    },
    distribution: {
      byGovernorate: membersByGov
        .map((g) => ({ name: g.governorate, count: g._count._all }))
        .sort((a, b) => b.count - a.count),
      byRank: membersByRank
        .map((r) => ({ name: r.judicialRank, count: r._count._all }))
        .sort((a, b) => b.count - a.count),
    },
  });
}

async function listAll(req, res) {
  const page = Math.max(parseInt(req.query.page || '1', 10), 1);
  const limit = Math.min(Math.max(parseInt(req.query.limit || '20', 10), 1), 100);
  const skip = (page - 1) * limit;
  const status = req.query.status;

  const where = status ? { status } : {};
  const [items, total] = await Promise.all([
    prisma.user.findMany({
      where,
      skip,
      take: limit,
      include: { member: true },
      orderBy: { createdAt: 'desc' },
    }),
    prisma.user.count({ where }),
  ]);
  res.json({ items, total, page, limit });
}

// --- Password reset requests (admin-mediated) ---

const APPROVAL_WINDOW_MINUTES = 60;

async function resetRequestsList(req, res) {
  const requests = await prisma.passwordResetRequest.findMany({
    where: { status: 'PENDING' },
    include: {
      user: { include: { member: { select: { fullNameAr: true, mobile: true } } } },
    },
    orderBy: { createdAt: 'desc' },
    take: 100,
  });
  const items = requests.map((r) => ({
    id: r.id,
    userId: r.userId,
    name: r.user?.member?.fullNameAr || null,
    nationalId: r.user?.nationalId || null,
    mobile: r.user?.member?.mobile || null,
    createdAt: r.createdAt,
  }));
  res.json({ items });
}

async function resetRequestPendingCount(req, res) {
  const count = await prisma.passwordResetRequest.count({
    where: { status: 'PENDING' },
  });
  res.json({ count });
}

async function approveResetRequest(req, res) {
  const { id } = req.params;
  const reqRow = await prisma.passwordResetRequest.findUnique({
    where: { id },
    include: { user: { include: { member: { select: { fullNameAr: true } } } } },
  });
  if (!reqRow) return res.status(404).json({ error: 'not_found' });
  const approvalExpiresAt = new Date(
    Date.now() + APPROVAL_WINDOW_MINUTES * 60 * 1000
  );
  // Atomic state transition: only the first concurrent approver wins.
  const result = await prisma.passwordResetRequest.updateMany({
    where: { id, status: 'PENDING' },
    data: {
      status: 'APPROVED',
      approvedById: req.user.sub,
      approvedAt: new Date(),
      approvalExpiresAt,
    },
  });
  if (result.count === 0) {
    return res.status(400).json({ error: 'already_handled' });
  }
  await logAction(req.user.sub, 'APPROVE_PASSWORD_RESET', reqRow.userId, {
    name: reqRow.user?.member?.fullNameAr || null,
  });
  notif.notifyUser(reqRow.userId, {
    title: 'تمت الموافقة على استعادة كلمة المرور',
    body: 'تقدر دلوقتي تعيّن كلمة مرور جديدة من شاشة استعادة كلمة المرور',
    data: { type: 'PASSWORD_RESET_APPROVED' },
  }).catch(() => {});
  res.json({ ok: true });
}

async function rejectResetRequest(req, res) {
  const { id } = req.params;
  const reqRow = await prisma.passwordResetRequest.findUnique({
    where: { id },
    include: { user: { include: { member: { select: { fullNameAr: true } } } } },
  });
  if (!reqRow) return res.status(404).json({ error: 'not_found' });
  const result = await prisma.passwordResetRequest.updateMany({
    where: { id, status: 'PENDING' },
    data: { status: 'REJECTED' },
  });
  if (result.count === 0) {
    return res.status(400).json({ error: 'already_handled' });
  }
  await logAction(req.user.sub, 'REJECT_PASSWORD_RESET', reqRow.userId, {
    name: reqRow.user?.member?.fullNameAr || null,
  });
  notif.notifyUser(reqRow.userId, {
    title: 'لم تتم الموافقة على استعادة كلمة المرور',
    body: 'للمزيد تواصل مع إدارة النادي',
    data: { type: 'PASSWORD_RESET_REJECTED' },
  }).catch(() => {});
  res.json({ ok: true });
}

// Admin directly sets a new password for a member (e.g. walk-in support).
async function setMemberPassword(req, res) {
  const { id } = req.params; // member id
  const { newPassword } = req.body;
  const member = await prisma.member.findUnique({ where: { id } });
  if (!member) return res.status(404).json({ error: 'not_found' });
  // Can't reset a higher-or-equal-rank admin (also blocks self via the helper).
  const ok = await requireRankAbove(req, res, member.userId);
  if (!ok) return;

  const passwordHash = await bcrypt.hash(newPassword, 12);
  await prisma.user.update({
    where: { id: member.userId },
    data: { passwordHash },
  });
  // Sign the member out of all sessions for safety.
  await tokens.revokeAllForUser(member.userId);
  await logAction(req.user.sub, 'SET_MEMBER_PASSWORD', member.userId, {
    name: member.fullNameAr,
  });
  notif.notifyUser(member.userId, {
    title: 'تم تغيير كلمة المرور',
    body: 'قامت إدارة النادي بتعيين كلمة مرور جديدة لحسابك',
    data: { type: 'PASSWORD_CHANGED' },
  }).catch(() => {});
  res.json({ ok: true });
}

module.exports = {
  pendingList,
  suspendedList,
  approve,
  reject,
  suspend,
  reactivate,
  updateMember,
  deleteMember,
  setMemberPassword,
  broadcast,
  listAll,
  stats,
  memberLogs,
  allLogs,
  resetRequestsList,
  resetRequestPendingCount,
  approveResetRequest,
  rejectResetRequest,
};
