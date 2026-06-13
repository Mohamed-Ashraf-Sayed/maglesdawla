const fs = require('fs');
const path = require('path');
const prisma = require('../config/db');
const env = require('../config/env');
const { logAction } = require('../services/admin-log.service');

async function list(req, res) {
  const items = await prisma.employee.findMany({
    orderBy: [{ order: 'asc' }, { createdAt: 'asc' }],
  });
  res.json({ items });
}

async function create(req, res) {
  const { name, position, department, phone, workHours, photoUrl, order } = req.body;
  if (!name || !position) {
    return res.status(400).json({ error: 'name_and_position_required' });
  }
  const item = await prisma.employee.create({
    data: {
      name,
      position,
      department: department || null,
      phone: phone || null,
      workHours: workHours || null,
      photoUrl: photoUrl || null,
      order: typeof order === 'number' ? order : 0,
    },
  });
  logAction(req.user.sub, 'CREATE_EMPLOYEE', item.id, {
    name: item.name,
    position: item.position,
  });
  res.status(201).json({ item });
}

async function update(req, res) {
  const { name, position, department, phone, workHours, photoUrl, order } = req.body;
  const data = {};
  if (name !== undefined) data.name = name;
  if (position !== undefined) data.position = position;
  if (department !== undefined) data.department = department || null;
  if (phone !== undefined) data.phone = phone || null;
  if (workHours !== undefined) data.workHours = workHours || null;
  if (photoUrl !== undefined) data.photoUrl = photoUrl;
  if (typeof order === 'number') data.order = order;
  const item = await prisma.employee.update({
    where: { id: req.params.id },
    data,
  });
  logAction(req.user.sub, 'UPDATE_EMPLOYEE', item.id, { name: item.name });
  res.json({ item });
}

async function remove(req, res) {
  const item = await prisma.employee.findUnique({ where: { id: req.params.id } });
  if (!item) return res.status(404).json({ error: 'not_found' });
  if (item.photoUrl) {
    const fp = path.join(env.upload.dir, path.basename(item.photoUrl));
    fs.unlink(fp, () => {});
  }
  await prisma.employee.delete({ where: { id: req.params.id } });
  logAction(req.user.sub, 'DELETE_EMPLOYEE', item.id, { name: item.name });
  res.json({ ok: true });
}

module.exports = { list, create, update, remove };
