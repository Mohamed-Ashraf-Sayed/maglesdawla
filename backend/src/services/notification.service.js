const prisma = require('../config/db');
const env = require('../config/env');

async function sendOneSignal(payload) {
  if (!env.onesignal.appId || !env.onesignal.restApiKey) return;
  await fetch('https://api.onesignal.com/notifications', {
    method: 'POST',
    headers: {
      Authorization: `Key ${env.onesignal.restApiKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ app_id: env.onesignal.appId, ...payload }),
  });
}

async function notifyUser(userId, { title, body, data }) {
  await prisma.notification.create({
    data: { userId, title, body, data: data || null },
  });
  await sendOneSignal({
    include_aliases: { external_id: [userId] },
    target_channel: 'push',
    headings: { ar: title, en: title },
    contents: { ar: body, en: body },
    data: data || undefined,
  });
}

async function broadcast({ title, body, data }) {
  const users = await prisma.user.findMany({
    where: { status: 'APPROVED' },
    select: { id: true },
  });
  await prisma.notification.createMany({
    data: users.map((u) => ({ userId: u.id, title, body, data: data || null })),
  });
  await sendOneSignal({
    included_segments: ['All'],
    headings: { ar: title, en: title },
    contents: { ar: body, en: body },
    data: data || undefined,
  });
  return { delivered: users.length };
}

async function notifyAdmins({ title, body, data }) {
  const admins = await prisma.user.findMany({
    where: { role: { in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'APPROVED' },
    select: { id: true },
  });
  if (!admins.length) return;
  await prisma.notification.createMany({
    data: admins.map((a) => ({ userId: a.id, title, body, data: data || null })),
  });
  await sendOneSignal({
    include_aliases: { external_id: admins.map((a) => a.id) },
    target_channel: 'push',
    headings: { ar: title, en: title },
    contents: { ar: body, en: body },
    data: data || undefined,
  });
}

// Push-only notification to all members of a chat group (excluding the sender).
// Chat messages have their own screen, so we don't persist a Notification row.
async function notifyGroupMembers(groupId, { title, body, data, excludeUserId }) {
  const members = await prisma.chatGroupMember.findMany({
    where: { groupId },
    select: { userId: true },
  });
  const targets = members
    .map((m) => m.userId)
    .filter((id) => id !== excludeUserId);
  if (!targets.length) return;
  await sendOneSignal({
    include_aliases: { external_id: targets },
    target_channel: 'push',
    headings: { ar: title, en: title },
    contents: { ar: body, en: body },
    data: data || undefined,
  });
}

module.exports = { notifyUser, broadcast, notifyAdmins, notifyGroupMembers };
