const fs = require('fs');
const path = require('path');
const prisma = require('../config/db');
const env = require('../config/env');
const notif = require('../services/notification.service');
const { logAction } = require('../services/admin-log.service');

async function list(req, res) {
  const page = Math.max(parseInt(req.query.page || '1', 10), 1);
  const limit = Math.min(Math.max(parseInt(req.query.limit || '20', 10), 1), 100);
  const skip = (page - 1) * limit;

  const [items, total] = await Promise.all([
    prisma.contract.findMany({
      skip,
      take: limit,
      orderBy: { createdAt: 'desc' },
      include: { uploadedBy: { select: { email: true } } },
    }),
    prisma.contract.count(),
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
  const item = await prisma.contract.findUnique({
    where: { id: req.params.id },
    include: { uploadedBy: { select: { email: true } } },
  });
  if (!item) return res.status(404).json({ error: 'not_found' });
  res.json({ contract: item });
}

async function create(req, res) {
  if (!req.file) return res.status(400).json({ error: 'no_file' });
  const { title, description, category, notifyAll } = req.body;
  if (!title) {
    fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'title_required' });
  }
  const fileUrl = `/api/files/${req.file.filename}`;
  const item = await prisma.contract.create({
    data: {
      title,
      description: description || null,
      category: category || null,
      fileUrl,
      fileSize: req.file.size,
      uploadedById: req.user.sub,
    },
  });
  if (notifyAll === 'true' || notifyAll === true) {
    notif.broadcast({
      title: 'تعاقد جديد من النادي',
      body: title,
      data: { type: 'CONTRACT', contractId: item.id },
    }).catch(() => {});
  }
  logAction(req.user.sub, 'CREATE_CONTRACT', item.id, { title });
  res.status(201).json({ contract: item });
}

async function update(req, res) {
  const { title, description, category } = req.body;
  const data = {};
  if (title !== undefined) data.title = title;
  if (description !== undefined) data.description = description;
  if (category !== undefined) data.category = category;

  // If a new file was uploaded, replace the old one
  if (req.file) {
    const existing = await prisma.contract.findUnique({ where: { id: req.params.id } });
    if (!existing) {
      fs.unlink(req.file.path, () => {});
      return res.status(404).json({ error: 'not_found' });
    }
    // Delete the old file
    if (existing.fileUrl) {
      const oldPath = path.join(env.upload.dir, path.basename(existing.fileUrl));
      fs.unlink(oldPath, () => {});
    }
    data.fileUrl = `/api/files/${req.file.filename}`;
    data.fileSize = req.file.size;
  }

  const item = await prisma.contract.update({ where: { id: req.params.id }, data });
  logAction(req.user.sub, 'UPDATE_CONTRACT', item.id, { title: item.title });
  res.json({ contract: item });
}

async function remove(req, res) {
  const item = await prisma.contract.findUnique({ where: { id: req.params.id } });
  if (!item) return res.status(404).json({ error: 'not_found' });

  // Delete physical file (handles both old /uploads/ and new /api/files/ paths)
  if (item.fileUrl) {
    const fp = path.join(env.upload.dir, path.basename(item.fileUrl));
    fs.unlink(fp, () => {});
  }
  await prisma.contract.delete({ where: { id: req.params.id } });
  logAction(req.user.sub, 'DELETE_CONTRACT', req.params.id, { title: item.title });
  res.json({ ok: true });
}

module.exports = { list, getOne, create, update, remove };
