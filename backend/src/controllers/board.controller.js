const fs = require('fs');
const path = require('path');
const prisma = require('../config/db');
const env = require('../config/env');
const { logAction } = require('../services/admin-log.service');

async function list(req, res) {
  const items = await prisma.boardMember.findMany({
    orderBy: [{ order: 'asc' }, { createdAt: 'asc' }],
  });
  res.json({ items });
}

async function create(req, res) {
  const { name, clubRole, courtRole, photoUrl, order } = req.body;
  if (!name || !clubRole) {
    return res.status(400).json({ error: 'name_and_role_required' });
  }
  const item = await prisma.boardMember.create({
    data: {
      name,
      clubRole,
      courtRole: courtRole || null,
      photoUrl: photoUrl || null,
      order: typeof order === 'number' ? order : 0,
    },
  });
  logAction(req.user.sub, 'CREATE_BOARD_MEMBER', item.id, {
    name: item.name,
    clubRole: item.clubRole,
  });
  res.status(201).json({ item });
}

async function update(req, res) {
  const { name, clubRole, courtRole, photoUrl, order } = req.body;
  const data = {};
  if (name !== undefined) data.name = name;
  if (clubRole !== undefined) data.clubRole = clubRole;
  if (courtRole !== undefined) data.courtRole = courtRole;
  if (photoUrl !== undefined) data.photoUrl = photoUrl;
  if (typeof order === 'number') data.order = order;
  const item = await prisma.boardMember.update({
    where: { id: req.params.id },
    data,
  });
  logAction(req.user.sub, 'UPDATE_BOARD_MEMBER', item.id, { name: item.name });
  res.json({ item });
}

async function remove(req, res) {
  const item = await prisma.boardMember.findUnique({ where: { id: req.params.id } });
  if (!item) return res.status(404).json({ error: 'not_found' });
  if (item.photoUrl) {
    const fp = path.join(env.upload.dir, path.basename(item.photoUrl));
    fs.unlink(fp, () => {});
  }
  await prisma.boardMember.delete({ where: { id: req.params.id } });
  logAction(req.user.sub, 'DELETE_BOARD_MEMBER', item.id, { name: item.name });
  res.json({ ok: true });
}

module.exports = { list, create, update, remove };
