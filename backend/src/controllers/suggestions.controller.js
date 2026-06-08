const prisma = require('../config/db');
const notif = require('../services/notification.service');

const VALID_TYPES = ['SUGGESTION', 'COMPLAINT'];
const VALID_STATUSES = ['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

function isAdminUser(user) {
  return user.role === 'ADMIN' || user.role === 'SUPER_ADMIN';
}

function publicSuggestion(s, viewer) {
  const isOwner = s.userId === viewer.sub;
  const isAdmin = isAdminUser(viewer);
  return {
    id: s.id,
    type: s.type,
    subject: s.subject,
    body: s.body,
    status: s.status,
    isAnonymous: s.isAnonymous,
    adminResponse: s.adminResponse,
    respondedAt: s.respondedAt,
    createdAt: s.createdAt,
    user: (s.isAnonymous && !isAdmin && !isOwner)
      ? null
      : (s.user ? { id: s.user.id, email: s.user.email } : null),
  };
}

async function listMine(req, res) {
  const items = await prisma.suggestion.findMany({
    where: { userId: req.user.sub },
    orderBy: { createdAt: 'desc' },
    include: { user: { select: { id: true, email: true } } },
  });
  res.json({ items: items.map((s) => publicSuggestion(s, req.user)) });
}

async function getOne(req, res) {
  const item = await prisma.suggestion.findUnique({
    where: { id: req.params.id },
    include: { user: { select: { id: true, email: true } } },
  });
  if (!item) return res.status(404).json({ error: 'not_found' });
  if (item.userId !== req.user.sub && !isAdminUser(req.user)) {
    return res.status(403).json({ error: 'forbidden' });
  }
  res.json({ suggestion: publicSuggestion(item, req.user) });
}

async function create(req, res) {
  const { type, subject, body, isAnonymous } = req.body;
  if (!VALID_TYPES.includes(type)) return res.status(400).json({ error: 'invalid_type' });
  if (!subject || !body) return res.status(400).json({ error: 'subject_body_required' });

  const item = await prisma.suggestion.create({
    data: {
      type,
      subject,
      body,
      isAnonymous: !!isAnonymous,
      userId: req.user.sub,
    },
  });
  const isComplaint = type === 'COMPLAINT';
  notif.notifyAdmins({
    title: isComplaint ? 'شكوى جديدة' : 'اقتراح جديد',
    body: subject,
    data: { type: 'NEW_SUGGESTION', suggestionId: item.id },
  }).catch(() => {});
  res.status(201).json({ suggestion: publicSuggestion(item, req.user) });
}

// Admin actions
async function listAll(req, res) {
  const status = req.query.status;
  const where = status && VALID_STATUSES.includes(status) ? { status } : {};
  const items = await prisma.suggestion.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    include: { user: { select: { id: true, email: true } } },
  });
  res.json({ items: items.map((s) => publicSuggestion(s, req.user)) });
}

async function respond(req, res) {
  const { response, status } = req.body;
  const data = {};
  if (response !== undefined) {
    data.adminResponse = response;
    data.respondedAt = new Date();
    data.respondedById = req.user.sub;
  }
  if (status && VALID_STATUSES.includes(status)) {
    data.status = status;
  }
  const item = await prisma.suggestion.update({
    where: { id: req.params.id },
    data,
    include: { user: { select: { id: true, email: true } } },
  });
  if (response !== undefined && response) {
    const isComplaint = item.type === 'COMPLAINT';
    notif.notifyUser(item.userId, {
      title: isComplaint ? 'رد على شكواك' : 'رد على اقتراحك',
      body: item.subject,
      data: { type: 'SUGGESTION_RESPONSE', suggestionId: item.id },
    }).catch(() => {});
  }
  res.json({ suggestion: publicSuggestion(item, req.user) });
}

async function remove(req, res) {
  const item = await prisma.suggestion.findUnique({ where: { id: req.params.id } });
  if (!item) return res.status(404).json({ error: 'not_found' });
  if (item.userId !== req.user.sub && !isAdminUser(req.user)) {
    return res.status(403).json({ error: 'forbidden' });
  }
  await prisma.suggestion.delete({ where: { id: req.params.id } });
  res.json({ ok: true });
}

module.exports = { listMine, getOne, create, listAll, respond, remove };
