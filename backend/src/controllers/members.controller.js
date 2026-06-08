const prisma = require('../config/db');
const { encrypt } = require('../utils/crypto');

const memberPublicSelect = {
  id: true,
  fullNameAr: true,
  fullNameEn: true,
  photoUrl: true,
  judicialRank: true,
  currentCourt: true,
  mobile: true,
  secondaryMobile: true,
  homePhone: true,
  whatsapp: true,
  emailSecondary: true,
  birthDate: true,
  address: true,
  correspondenceAddress: true,
  appointmentDate: true,
  governorate: true,
  specialization: true,
  currentPosition: true,
  workPlace: true,
  accountingUnit: true,
  idFrontUrl: true,
  idBackUrl: true,
  membershipCardUrl: true,
  user: { select: { id: true, email: true, nationalId: true, status: true } },
};

async function list(req, res) {
  const page = Math.max(parseInt(req.query.page || '1', 10), 1);
  const limit = Math.min(Math.max(parseInt(req.query.limit || '20', 10), 1), 100);
  const skip = (page - 1) * limit;

  const { q, governorate, judicialRank, specialization, court } = req.query;

  const where = {
    // Show approved MEMBER/ADMIN/SUPER_ADMIN only — hide EDITOR-role staff
    // accounts from the public directory.
    user: { status: 'APPROVED', role: { not: 'EDITOR' } },
    ...(governorate && { governorate }),
    ...(judicialRank && { judicialRank }),
    ...(specialization && { specialization }),
    ...(court && { currentCourt: { contains: court, mode: 'insensitive' } }),
    ...(q && {
      OR: [
        { fullNameAr: { contains: q, mode: 'insensitive' } },
        { fullNameEn: { contains: q, mode: 'insensitive' } },
        { currentCourt: { contains: q, mode: 'insensitive' } },
        { specialization: { contains: q, mode: 'insensitive' } },
      ],
    }),
  };

  const [items, total] = await Promise.all([
    prisma.member.findMany({
      where,
      skip,
      take: limit,
      orderBy: { fullNameAr: 'asc' },
      select: memberPublicSelect,
    }),
    prisma.member.count({ where }),
  ]);

  res.json({ items, total, page, limit, hasMore: skip + items.length < total });
}

async function getOne(req, res) {
  const member = await prisma.member.findUnique({
    where: { id: req.params.id },
    select: memberPublicSelect,
  });
  if (!member) return res.status(404).json({ error: 'not_found' });
  res.json({ member });
}

async function getMine(req, res) {
  const member = await prisma.member.findUnique({
    where: { userId: req.user.sub },
    select: memberPublicSelect,
  });
  if (!member) return res.status(404).json({ error: 'not_found' });
  res.json({ member });
}

const editableFields = [
  'fullNameAr', 'fullNameEn', 'judicialRank', 'currentCourt',
  'mobile', 'secondaryMobile', 'homePhone', 'whatsapp', 'emailSecondary',
  'birthDate', 'address', 'correspondenceAddress',
  'appointmentDate', 'governorate', 'specialization', 'currentPosition',
  'workPlace', 'accountingUnit',
];

async function updateMine(req, res) {
  const data = {};
  for (const k of editableFields) {
    if (k in req.body) data[k] = req.body[k];
  }
  if (data.birthDate) data.birthDate = new Date(data.birthDate);
  if (data.appointmentDate) data.appointmentDate = new Date(data.appointmentDate);
  if ('nationalId' in req.body && req.body.nationalId) {
    data.nationalIdEnc = encrypt(req.body.nationalId);
  }

  const member = await prisma.member.update({
    where: { userId: req.user.sub },
    data,
    select: memberPublicSelect,
  });
  res.json({ member });
}

async function uploadPhoto(req, res) {
  if (!req.file) return res.status(400).json({ error: 'no_file' });
  const photoUrl = `/api/files/${req.file.filename}`;
  const member = await prisma.member.update({
    where: { userId: req.user.sub },
    data: { photoUrl },
    select: memberPublicSelect,
  });
  res.json({ member });
}

async function getFilters(_req, res) {
  const [governorates, ranks, specializations] = await Promise.all([
    prisma.member.findMany({
      where: { governorate: { not: null }, user: { status: 'APPROVED', role: { not: 'EDITOR' } } },
      select: { governorate: true },
      distinct: ['governorate'],
    }),
    prisma.member.findMany({
      where: { user: { status: 'APPROVED', role: { not: 'EDITOR' } } },
      select: { judicialRank: true },
      distinct: ['judicialRank'],
    }),
    prisma.member.findMany({
      where: { specialization: { not: null }, user: { status: 'APPROVED', role: { not: 'EDITOR' } } },
      select: { specialization: true },
      distinct: ['specialization'],
    }),
  ]);
  res.json({
    governorates: governorates.map((x) => x.governorate).filter(Boolean).sort(),
    ranks: ranks.map((x) => x.judicialRank).filter(Boolean).sort(),
    specializations: specializations.map((x) => x.specialization).filter(Boolean).sort(),
  });
}

module.exports = { list, getOne, getMine, updateMine, uploadPhoto, getFilters };
