const prisma = require('../config/db');
const notif = require('../services/notification.service');
const { logAction } = require('../services/admin-log.service');

async function list(req, res) {
  const page = Math.max(parseInt(req.query.page || '1', 10), 1);
  const limit = Math.min(Math.max(parseInt(req.query.limit || '50', 10), 1), 100);
  const skip = (page - 1) * limit;

  const { upcoming } = req.query;
  const where = upcoming === 'true' ? { startsAt: { gte: new Date() } } : {};

  const [items, total] = await Promise.all([
    prisma.event.findMany({
      where,
      skip,
      take: limit,
      // News (no date) and events (with date) both ordered by latest first.
      // When `upcoming=true` we still want soonest-first.
      orderBy: upcoming === 'true'
        ? { startsAt: 'asc' }
        : [{ startsAt: 'desc' }, { createdAt: 'desc' }],
      include: { createdBy: { select: { email: true } } },
    }),
    prisma.event.count({ where }),
  ]);
  res.json({
    items,
    total,
    page,
    limit,
    hasMore: skip + items.length < total,
  });
}

async function getOne(req, res) {
  const item = await prisma.event.findUnique({
    where: { id: req.params.id },
    include: { createdBy: { select: { email: true } } },
  });
  if (!item) return res.status(404).json({ error: 'not_found' });
  res.json({ event: item });
}

async function create(req, res) {
  const { title, description, location, imageUrl, category, startsAt, endsAt, notifyAll } = req.body;
  if (!title) {
    return res.status(400).json({ error: 'title_required' });
  }
  const item = await prisma.event.create({
    data: {
      title,
      description: description || null,
      location: location || null,
      imageUrl: imageUrl || null,
      category: category || null,
      startsAt: startsAt ? new Date(startsAt) : null,
      endsAt: endsAt ? new Date(endsAt) : null,
      createdById: req.user.sub,
    },
  });
  if (notifyAll) {
    notif.broadcast({
      title: startsAt ? 'مناسبة جديدة' : 'خبر جديد',
      body: title,
      data: { type: 'EVENT', eventId: item.id },
    }).catch(() => {});
  }
  logAction(req.user.sub, 'CREATE_EVENT', item.id, { title });
  res.status(201).json({ event: item });
}

async function update(req, res) {
  const editable = ['title', 'description', 'location', 'imageUrl', 'category'];
  const data = {};
  for (const k of editable) if (k in req.body) data[k] = req.body[k];
  if ('startsAt' in req.body) {
    data.startsAt = req.body.startsAt ? new Date(req.body.startsAt) : null;
  }
  if ('endsAt' in req.body) {
    data.endsAt = req.body.endsAt ? new Date(req.body.endsAt) : null;
  }
  const item = await prisma.event.update({ where: { id: req.params.id }, data });
  logAction(req.user.sub, 'UPDATE_EVENT', item.id, { title: item.title });
  res.json({ event: item });
}

async function remove(req, res) {
  const existing = await prisma.event.findUnique({
    where: { id: req.params.id },
    select: { title: true },
  });
  await prisma.event.delete({ where: { id: req.params.id } });
  logAction(req.user.sub, 'DELETE_EVENT', req.params.id, {
    title: existing?.title || null,
  });
  res.json({ ok: true });
}

module.exports = { list, getOne, create, update, remove };
