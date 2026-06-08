const bcrypt = require('bcryptjs');
const prisma = require('../config/db');
const { encrypt } = require('../utils/crypto');
const tokens = require('../services/tokens.service');
const emailCtrl = require('./email.controller');
const notif = require('../services/notification.service');

function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    nationalId: user.nationalId,
    role: user.role,
    status: user.status,
    emailVerified: user.emailVerifiedAt != null,
    rejectionReason:
      user.status === 'REJECTED' ? user.rejectionReason || null : null,
  };
}

function clientMeta(req) {
  return {
    userAgent: (req.headers['user-agent'] || '').slice(0, 200),
    ipAddress: req.ip,
  };
}

async function register(req, res) {
  const {
    email,
    password,
    nationalId,
    fullNameAr,
    fullNameEn,
    judicialRank,
    currentCourt,
    workPlace,
    accountingUnit,
    mobile,
    secondaryMobile,
    homePhone,
    whatsapp,
    emailSecondary,
    birthDate,
    address,
    correspondenceAddress,
    appointmentDate,
    governorate,
    specialization,
    currentPosition,
  } = req.body;

  if (!nationalId || !mobile || !whatsapp) {
    return res.status(400).json({ error: 'missing_required_fields' });
  }

  // Required ID card images
  const idFront = req.files?.idFront?.[0];
  const idBack = req.files?.idBack?.[0];
  const membershipCard = req.files?.membershipCard?.[0];
  const profilePhoto = req.files?.profilePhoto?.[0];
  if (!idFront || !idBack) {
    return res.status(400).json({ error: 'id_images_required' });
  }

  if (email) {
    const existingEmail = await prisma.user.findUnique({ where: { email } });
    if (existingEmail) return res.status(409).json({ error: 'email_taken' });
  }
  const existingNid = await prisma.user.findUnique({ where: { nationalId } });
  if (existingNid) return res.status(409).json({ error: 'national_id_taken' });

  const passwordHash = await bcrypt.hash(password, 12);

  const user = await prisma.user.create({
    data: {
      email: email || `${nationalId}@maglesdawla.local`,
      nationalId,
      passwordHash,
      role: 'MEMBER',
      status: 'PENDING',
      member: {
        create: {
          fullNameAr,
          fullNameEn: fullNameEn || null,
          judicialRank,
          currentCourt: currentCourt || workPlace || '',
          workPlace: workPlace || null,
          accountingUnit: accountingUnit || null,
          mobile,
          secondaryMobile: secondaryMobile || null,
          homePhone: homePhone || null,
          whatsapp,
          emailSecondary: emailSecondary || null,
          birthDate: birthDate ? new Date(birthDate) : null,
          address: address || null,
          correspondenceAddress: correspondenceAddress || null,
          nationalIdEnc: encrypt(nationalId),
          idFrontUrl: `/api/files/${idFront.filename}`,
          idBackUrl: `/api/files/${idBack.filename}`,
          membershipCardUrl: membershipCard ? `/api/files/${membershipCard.filename}` : null,
          photoUrl: profilePhoto ? `/api/files/${profilePhoto.filename}` : null,
          appointmentDate: appointmentDate ? new Date(appointmentDate) : null,
          governorate: governorate || null,
          specialization: specialization || null,
          currentPosition: currentPosition || null,
        },
      },
    },
  });

  // Send email verification code (best effort)
  emailCtrl.sendVerificationCode(user.id, user.email).catch(() => {});

  // Notify admins of new pending registration
  notif.notifyAdmins({
    title: 'طلب تسجيل جديد',
    body: `${fullNameAr} - ${judicialRank}`,
    data: { type: 'NEW_REGISTRATION', userId: user.id },
  }).catch(() => {});

  // Issue a session so the (pending) member can poll their approval status.
  // Protected routes stay blocked by requireApproved until an admin approves.
  const session = await tokens.issueTokens(user, clientMeta(req));
  return res.status(201).json({
    ...session,
    message: 'awaiting_approval',
  });
}

async function login(req, res) {
  const { email, nationalId, password } = req.body;
  if (!password || (!email && !nationalId)) {
    return res.status(400).json({ error: 'missing_credentials' });
  }
  const where = nationalId ? { nationalId } : { email };
  const user = await prisma.user.findUnique({ where });
  if (!user) return res.status(401).json({ error: 'invalid_credentials' });
  const ok = await bcrypt.compare(password, user.passwordHash);
  if (!ok) return res.status(401).json({ error: 'invalid_credentials' });

  if (user.status === 'REJECTED') {
    return res.status(403).json({ error: 'rejected', reason: user.rejectionReason });
  }
  if (user.status === 'SUSPENDED') {
    return res.status(403).json({ error: 'suspended' });
  }

  const result = await tokens.issueTokens(user, clientMeta(req));
  return res.json(result);
}

async function refresh(req, res) {
  const { refreshToken } = req.body;
  if (!refreshToken) return res.status(400).json({ error: 'missing_token' });

  const result = await tokens.rotateRefresh(refreshToken, clientMeta(req));
  if (result.error) {
    const code = ['suspended', 'rejected'].includes(result.error) ? 403 : 401;
    return res.status(code).json({ error: result.error });
  }
  return res.json(result);
}

async function logout(req, res) {
  const { refreshToken } = req.body;
  await tokens.revokeRefresh(refreshToken);
  res.json({ ok: true });
}

async function me(req, res) {
  const user = await prisma.user.findUnique({
    where: { id: req.user.sub },
    include: { member: true },
  });
  if (!user) return res.status(404).json({ error: 'not_found' });
  return res.json({ user: publicUser(user), member: user.member });
}

async function deleteAccount(req, res) {
  const { password } = req.body;
  const user = await prisma.user.findUnique({ where: { id: req.user.sub } });
  if (!user) return res.status(404).json({ error: 'not_found' });

  // Confirm password before destructive action
  const ok = await bcrypt.compare(password || '', user.passwordHash);
  if (!ok) return res.status(403).json({ error: 'invalid_password' });

  // Block self-delete for last SUPER_ADMIN
  if (user.role === 'SUPER_ADMIN') {
    const otherSuperAdmins = await prisma.user.count({
      where: { role: 'SUPER_ADMIN', id: { not: user.id } },
    });
    if (otherSuperAdmins === 0) {
      return res.status(400).json({ error: 'last_super_admin' });
    }
  }

  // onDelete: Cascade handles member, refreshTokens, devices, etc.
  await prisma.user.delete({ where: { id: user.id } });

  return res.json({ ok: true });
}

module.exports = { register, login, refresh, logout, me, deleteAccount };
