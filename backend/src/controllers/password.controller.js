const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const prisma = require('../config/db');
const email = require('../services/email.service');
const tokens = require('../services/tokens.service');

const RESET_CODE_TTL_MINUTES = 15;

function generateCode() {
  // 6-digit numeric code, easy to type
  return Math.floor(100000 + Math.random() * 900000).toString();
}

function hashCode(code) {
  return crypto.createHash('sha256').update(code).digest('hex');
}

// Step 1: request a reset code
async function requestReset(req, res) {
  const { email: targetEmail } = req.body;
  // Always return same response to avoid email enumeration
  const genericResponse = { ok: true, message: 'if_email_exists_code_sent' };

  const user = await prisma.user.findUnique({ where: { email: targetEmail } });
  if (!user) return res.json(genericResponse);
  if (user.status === 'REJECTED' || user.status === 'SUSPENDED') {
    return res.json(genericResponse);
  }

  // Throttle: max 3 active codes per hour per user
  const recentCount = await prisma.passwordReset.count({
    where: {
      userId: user.id,
      createdAt: { gte: new Date(Date.now() - 60 * 60 * 1000) },
      usedAt: null,
    },
  });
  if (recentCount >= 3) {
    return res.status(429).json({ error: 'too_many_requests' });
  }

  const code = generateCode();
  await prisma.passwordReset.create({
    data: {
      userId: user.id,
      tokenHash: hashCode(code),
      expiresAt: new Date(Date.now() + RESET_CODE_TTL_MINUTES * 60 * 1000),
    },
  });

  await email.sendPasswordResetCode(user.email, code).catch(() => {});

  return res.json(genericResponse);
}

// Step 2: verify code (optional pre-check) - returns ok if valid
async function verifyCode(req, res) {
  const { email: targetEmail, code } = req.body;
  const user = await prisma.user.findUnique({ where: { email: targetEmail } });
  if (!user) return res.status(400).json({ error: 'invalid_code' });

  const reset = await prisma.passwordReset.findFirst({
    where: {
      userId: user.id,
      tokenHash: hashCode(code),
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });
  if (!reset) return res.status(400).json({ error: 'invalid_code' });
  return res.json({ ok: true });
}

// Step 3: actually reset password
async function resetPassword(req, res) {
  const { email: targetEmail, code, newPassword } = req.body;
  const user = await prisma.user.findUnique({ where: { email: targetEmail } });
  if (!user) return res.status(400).json({ error: 'invalid_code' });

  const reset = await prisma.passwordReset.findFirst({
    where: {
      userId: user.id,
      tokenHash: hashCode(code),
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });
  if (!reset) return res.status(400).json({ error: 'invalid_code' });

  const passwordHash = await bcrypt.hash(newPassword, 12);

  await prisma.$transaction([
    prisma.user.update({ where: { id: user.id }, data: { passwordHash } }),
    prisma.passwordReset.update({
      where: { id: reset.id },
      data: { usedAt: new Date() },
    }),
    // Invalidate all other reset codes
    prisma.passwordReset.updateMany({
      where: { userId: user.id, usedAt: null },
      data: { usedAt: new Date() },
    }),
  ]);

  // Invalidate all sessions
  await tokens.revokeAllForUser(user.id);

  return res.json({ ok: true });
}

// ---------------------------------------------------------------------------
// Admin-mediated reset (national ID + registered mobile, then admin approval)
// ---------------------------------------------------------------------------

const notif = require('../services/notification.service');

const APPROVAL_WINDOW_MINUTES = 60; // member can set a new pass within this window
const REQUEST_TTL_HOURS = 48; // pending request auto-expires for matching purposes

// Convert Arabic/Persian digits to English so stored values (which may have
// been entered in Arabic numerals) compare correctly against user input.
function toEnglishDigits(s) {
  if (s === null || s === undefined) return '';
  const map = {
    '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
    '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
    '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
    '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
  };
  return String(s).replace(/[٠-٩۰-۹]/g, (d) => map[d] || d);
}

// Strip everything except digits/plus so "+201..." and "01..." style numbers
// compare on their digits.
function normalizePhone(s) {
  return toEnglishDigits(s).replace(/[^\d]/g, '');
}

// Normalize an Arabic name for comparison: drop diacritics/tatweel, unify
// common letter variants, collapse whitespace.
function normalizeArabicName(s) {
  return String(s || '')
    .replace(/[ً-ٰٟ]/g, '') // tashkeel
    .replace(/ـ/g, '') // tatweel
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ')
    .trim();
}

// Locate the user by national ID and verify the supplied mobile matches the
// registered mobile (or whatsapp). Returns the user (with member) or null.
async function findUserByIdAndMobile(nationalId, mobile) {
  if (!nationalId || !mobile) return null;
  const nid = toEnglishDigits(String(nationalId).trim());
  const user = await prisma.user.findUnique({
    where: { nationalId: nid },
    include: { member: true },
  });
  if (!user || !user.member) return null;
  if (user.status === 'REJECTED' || user.status === 'SUSPENDED') return null;
  const input = normalizePhone(mobile);
  const registered = [user.member.mobile, user.member.whatsapp, user.member.secondaryMobile]
    .filter(Boolean)
    .map((x) => normalizePhone(x));
  // Match on the last 10–11 significant digits to tolerate +20 / leading-zero
  // differences between what's stored and what the user types.
  const matches = registered.some((r) => {
    if (!r || !input) return false;
    if (r === input) return true;
    const a = r.slice(-10);
    const b = input.slice(-10);
    return a.length === 10 && a === b;
  });
  if (!matches) return null;
  return user;
}

// Step 1: member requests a reset (admin will approve).
async function requestResetByNationalId(req, res) {
  const { nationalId, mobile, fullName } = req.body;
  const user = await findUserByIdAndMobile(nationalId, mobile);
  if (!user) {
    return res.status(400).json({ error: 'id_mobile_mismatch' });
  }
  // Extra identity check: the full name must match the registered one.
  if (
    normalizeArabicName(fullName) !==
    normalizeArabicName(user.member.fullNameAr)
  ) {
    return res.status(400).json({ error: 'id_mobile_mismatch' });
  }

  // Reuse an existing pending/approved request if it's still valid, else create.
  const existing = await prisma.passwordResetRequest.findFirst({
    where: {
      userId: user.id,
      status: { in: ['PENDING', 'APPROVED'] },
      createdAt: { gte: new Date(Date.now() - REQUEST_TTL_HOURS * 60 * 60 * 1000) },
    },
    orderBy: { createdAt: 'desc' },
  });

  if (existing) {
    // If already approved and still inside the window, tell the client.
    if (
      existing.status === 'APPROVED' &&
      existing.approvalExpiresAt &&
      existing.approvalExpiresAt > new Date()
    ) {
      return res.json({ ok: true, status: 'APPROVED' });
    }
    if (existing.status === 'PENDING') {
      return res.json({ ok: true, status: 'PENDING' });
    }
  }

  await prisma.passwordResetRequest.create({
    data: { userId: user.id, status: 'PENDING' },
  });

  notif.notifyAdmins({
    title: 'طلب استعادة كلمة مرور',
    body: `العضو ${user.member.fullNameAr} طلب استعادة كلمة المرور`,
    data: { type: 'PASSWORD_RESET_REQUEST', userId: user.id },
  }).catch(() => {});

  return res.json({ ok: true, status: 'PENDING' });
}

// Step 2: member polls the status of their request.
async function resetRequestStatus(req, res) {
  const { nationalId, mobile } = req.query;
  const user = await findUserByIdAndMobile(nationalId, mobile);
  if (!user) return res.status(400).json({ error: 'id_mobile_mismatch' });

  // Look at the latest request of any actionable status so the member learns
  // when they've been REJECTED (not just PENDING/APPROVED).
  const reqRow = await prisma.passwordResetRequest.findFirst({
    where: {
      userId: user.id,
      status: { in: ['PENDING', 'APPROVED', 'REJECTED'] },
      createdAt: { gte: new Date(Date.now() - REQUEST_TTL_HOURS * 60 * 60 * 1000) },
    },
    orderBy: { createdAt: 'desc' },
  });

  if (!reqRow) return res.json({ status: 'NONE' });
  if (reqRow.status === 'REJECTED') return res.json({ status: 'REJECTED' });
  if (
    reqRow.status === 'APPROVED' &&
    (!reqRow.approvalExpiresAt || reqRow.approvalExpiresAt <= new Date())
  ) {
    return res.json({ status: 'EXPIRED' });
  }
  return res.json({ status: reqRow.status });
}

// Step 3: member sets a new password after admin approval.
async function resetByApproval(req, res) {
  const { nationalId, mobile, newPassword } = req.body;
  const user = await findUserByIdAndMobile(nationalId, mobile);
  if (!user) return res.status(400).json({ error: 'id_mobile_mismatch' });

  const reqRow = await prisma.passwordResetRequest.findFirst({
    where: { userId: user.id, status: 'APPROVED' },
    orderBy: { approvedAt: 'desc' },
  });
  if (!reqRow) return res.status(400).json({ error: 'not_approved' });
  if (!reqRow.approvalExpiresAt || reqRow.approvalExpiresAt <= new Date()) {
    return res.status(400).json({ error: 'approval_expired' });
  }

  const passwordHash = await bcrypt.hash(newPassword, 12);
  await prisma.$transaction([
    prisma.user.update({ where: { id: user.id }, data: { passwordHash } }),
    prisma.passwordResetRequest.update({
      where: { id: reqRow.id },
      data: { status: 'USED', usedAt: new Date() },
    }),
  ]);

  // Sign out every existing session for safety.
  await tokens.revokeAllForUser(user.id);

  return res.json({ ok: true });
}

module.exports = {
  requestReset,
  verifyCode,
  resetPassword,
  requestResetByNationalId,
  resetRequestStatus,
  resetByApproval,
};
