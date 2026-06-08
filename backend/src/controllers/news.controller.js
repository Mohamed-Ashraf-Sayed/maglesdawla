const prisma = require('../config/db');
const notif = require('../services/notification.service');

async function list(req, res) {
  const page = Math.max(parseInt(req.query.page || '1', 10), 1);
  const limit = Math.min(Math.max(parseInt(req.query.limit || '20', 10), 1), 50);
  const skip = (page - 1) * limit;

  const where = { isPublished: true };
  const [items, total] = await Promise.all([
    prisma.news.findMany({
      where,
      skip,
      take: limit,
      orderBy: { publishedAt: 'desc' },
      include: { author: { select: { id: true, email: true } } },
    }),
    prisma.news.count({ where }),
  ]);
  res.json({ items, total, page, limit, hasMore: skip + items.length < total });
}

async function getOne(req, res) {
  const item = await prisma.news.findUnique({
    where: { id: req.params.id },
    include: { author: { select: { id: true, email: true } } },
  });
  if (!item || !item.isPublished) return res.status(404).json({ error: 'not_found' });
  res.json({ news: item });
}

async function create(req, res) {
  const { title, body, imageUrl, category, notifyAll } = req.body;
  const item = await prisma.news.create({
    data: {
      title,
      body,
      imageUrl: imageUrl || null,
      category: category || null,
      authorId: req.user.sub,
    },
  });
  if (notifyAll) {
    notif.broadcast({
      title: 'خبر جديد من النادي',
      body: title,
      data: { type: 'NEWS', newsId: item.id },
    }).catch(() => {});
  }
  res.status(201).json({ news: item });
}

async function update(req, res) {
  const { title, body, imageUrl, category, isPublished } = req.body;
  const data = {};
  if (title !== undefined) data.title = title;
  if (body !== undefined) data.body = body;
  if (imageUrl !== undefined) data.imageUrl = imageUrl;
  if (category !== undefined) data.category = category;
  if (isPublished !== undefined) data.isPublished = !!isPublished;
  const item = await prisma.news.update({ where: { id: req.params.id }, data });
  res.json({ news: item });
}

async function remove(req, res) {
  await prisma.news.delete({ where: { id: req.params.id } });
  res.json({ ok: true });
}

module.exports = { list, getOne, create, update, remove };
