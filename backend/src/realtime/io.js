const { Server } = require('socket.io');
const { verifyAccess } = require('../utils/jwt');
const env = require('../config/env');
const prisma = require('../config/db');

let io = null;

// userId -> number of active sockets (user is online while > 0)
const onlineCounts = new Map();

function roomName(groupId) {
  return `group:${groupId}`;
}

function isOnline(userId) {
  return (onlineCounts.get(userId) || 0) > 0;
}

function getOnlineUserIds() {
  return [...onlineCounts.keys()];
}

async function userGroupIds(userId) {
  const ms = await prisma.chatGroupMember.findMany({
    where: { userId },
    select: { groupId: true },
  });
  return ms.map((m) => m.groupId);
}

// Notify every group room the user belongs to about their presence change.
async function broadcastPresence(userId, online, lastSeenAt) {
  if (!io) return;
  const groupIds = await userGroupIds(userId);
  for (const gid of groupIds) {
    io.to(roomName(gid)).emit('presence', { userId, online, lastSeenAt });
  }
}

function initIo(server) {
  io = new Server(server, {
    cors: { origin: env.corsOrigin },
    transports: ['websocket', 'polling'],
  });

  io.use((socket, next) => {
    try {
      const raw =
        socket.handshake.auth?.token ||
        socket.handshake.headers.authorization ||
        '';
      const token = raw.startsWith('Bearer ') ? raw.slice(7) : raw;
      if (!token) return next(new Error('unauthorized'));
      const payload = verifyAccess(token);
      if (payload.status !== 'APPROVED') return next(new Error('not_approved'));
      socket.user = payload;
      next();
    } catch (e) {
      next(new Error('invalid_token'));
    }
  });

  io.on('connection', async (socket) => {
    const userId = socket.user.sub;

    // Resolve a display name for typing indicators.
    let userName = socket.user.email;
    try {
      const m = await prisma.member.findUnique({
        where: { userId },
        select: { fullNameAr: true },
      });
      if (m && m.fullNameAr) userName = m.fullNameAr;
    } catch (e) {
      /* ignore */
    }
    socket.userName = userName;

    // Join the user's group rooms.
    try {
      const groupIds = await userGroupIds(userId);
      for (const gid of groupIds) socket.join(roomName(gid));
    } catch (e) {
      /* ignore */
    }

    // Presence: first socket for this user → broadcast "online".
    const prev = onlineCounts.get(userId) || 0;
    onlineCounts.set(userId, prev + 1);
    if (prev === 0) broadcastPresence(userId, true, null).catch(() => {});

    socket.on('group:join', async (groupId) => {
      if (typeof groupId !== 'string') return;
      try {
        const m = await prisma.chatGroupMember.findUnique({
          where: { groupId_userId: { groupId, userId } },
        });
        if (m) socket.join(roomName(groupId));
      } catch (e) {
        /* ignore */
      }
    });

    socket.on('group:leave', (groupId) => {
      if (typeof groupId === 'string') socket.leave(roomName(groupId));
    });

    // Typing relay (transient, not persisted).
    socket.on('typing:start', (groupId) => {
      if (typeof groupId !== 'string') return;
      socket.to(roomName(groupId)).emit('typing', {
        groupId,
        userId,
        name: socket.userName,
        typing: true,
      });
    });
    socket.on('typing:stop', (groupId) => {
      if (typeof groupId !== 'string') return;
      socket
        .to(roomName(groupId))
        .emit('typing', { groupId, userId, typing: false });
    });

    // Read receipts: mark the group read for this user + broadcast.
    socket.on('group:read', async (groupId) => {
      if (typeof groupId !== 'string') return;
      try {
        const now = new Date();
        await prisma.chatGroupMember.updateMany({
          where: { groupId, userId },
          data: { lastReadAt: now },
        });
        io.to(roomName(groupId)).emit('group:read', {
          groupId,
          userId,
          lastReadAt: now.toISOString(),
        });
      } catch (e) {
        /* ignore */
      }
    });

    socket.on('disconnect', async () => {
      const c = (onlineCounts.get(userId) || 1) - 1;
      if (c > 0) {
        onlineCounts.set(userId, c);
        return;
      }
      onlineCounts.delete(userId);
      const lastSeenAt = new Date();
      try {
        await prisma.user.update({
          where: { id: userId },
          data: { lastSeenAt },
        });
      } catch (e) {
        /* ignore */
      }
      broadcastPresence(userId, false, lastSeenAt.toISOString()).catch(() => {});
    });
  });

  return io;
}

function emitToGroup(groupId, event, payload) {
  if (io) io.to(roomName(groupId)).emit(event, payload);
}

module.exports = { initIo, emitToGroup, isOnline, getOnlineUserIds };
