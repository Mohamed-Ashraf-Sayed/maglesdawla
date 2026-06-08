const prisma = require('../config/db');

async function list(req, res) {
  const items = await prisma.notification.findMany({
    where: { userId: req.user.sub },
    orderBy: { createdAt: 'desc' },
    take: 100,
  });
  res.json({ items });
}

async function unreadCount(req, res) {
  const items = await prisma.notification.findMany({
    where: { userId: req.user.sub, readAt: null },
    select: { data: true },
  });
  const byType = {};
  for (const it of items) {
    const t = it.data?.type || 'OTHER';
    byType[t] = (byType[t] || 0) + 1;
  }
  res.json({ count: items.length, byType });
}

async function markRead(req, res) {
  await prisma.notification.updateMany({
    where: { id: req.params.id, userId: req.user.sub },
    data: { readAt: new Date() },
  });
  res.json({ ok: true });
}

async function markAllRead(req, res) {
  const { type, excludeTypes } = req.query;
  if (type) {
    await prisma.notification.updateMany({
      where: {
        userId: req.user.sub,
        readAt: null,
        data: { path: ['type'], equals: type },
      },
      data: { readAt: new Date() },
    });
  } else if (excludeTypes) {
    // Mark all unread except notifications whose type is in the excluded list.
    const excluded = String(excludeTypes).split(',').map((s) => s.trim()).filter(Boolean);
    const all = await prisma.notification.findMany({
      where: { userId: req.user.sub, readAt: null },
      select: { id: true, data: true },
    });
    const idsToMark = all
      .filter((n) => !excluded.includes(n.data?.type))
      .map((n) => n.id);
    if (idsToMark.length) {
      await prisma.notification.updateMany({
        where: { id: { in: idsToMark } },
        data: { readAt: new Date() },
      });
    }
  } else {
    await prisma.notification.updateMany({
      where: { userId: req.user.sub, readAt: null },
      data: { readAt: new Date() },
    });
  }
  res.json({ ok: true });
}

async function registerDevice(req, res) {
  const { token, platform } = req.body;
  if (!token || !['IOS', 'ANDROID'].includes(platform)) {
    return res.status(400).json({ error: 'invalid_input' });
  }
  await prisma.deviceToken.upsert({
    where: { token },
    update: { userId: req.user.sub, platform },
    create: { userId: req.user.sub, token, platform },
  });
  res.json({ ok: true });
}

async function unregisterDevice(req, res) {
  await prisma.deviceToken.deleteMany({
    where: { token: req.body.token, userId: req.user.sub },
  });
  res.json({ ok: true });
}

module.exports = { list, unreadCount, markRead, markAllRead, registerDevice, unregisterDevice };
