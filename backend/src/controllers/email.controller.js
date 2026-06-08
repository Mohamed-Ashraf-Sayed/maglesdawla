const crypto = require('crypto');
const prisma = require('../config/db');
const email = require('../services/email.service');

const VERIFY_CODE_TTL_MINUTES = 30;

function generateCode() {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

function hashCode(code) {
  return crypto.createHash('sha256').update(code).digest('hex');
}

async function sendVerificationCode(userId, userEmail) {
  // Throttle: max 3 codes per hour
  const recent = await prisma.emailVerification.count({
    where: {
      userId,
      createdAt: { gte: new Date(Date.now() - 60 * 60 * 1000) },
    },
  });
  if (recent >= 3) return { error: 'too_many_requests' };

  const code = generateCode();
  await prisma.emailVerification.create({
    data: {
      userId,
      tokenHash: hashCode(code),
      expiresAt: new Date(Date.now() + VERIFY_CODE_TTL_MINUTES * 60 * 1000),
    },
  });
  await email.sendVerificationCode(userEmail, code).catch(() => {});
  return { ok: true };
}

// User explicitly requests a new code
async function requestCode(req, res) {
  const user = await prisma.user.findUnique({ where: { id: req.user.sub } });
  if (!user) return res.status(404).json({ error: 'not_found' });
  if (user.emailVerifiedAt) return res.json({ ok: true, alreadyVerified: true });

  const result = await sendVerificationCode(user.id, user.email);
  if (result.error) return res.status(429).json({ error: result.error });
  return res.json({ ok: true });
}

// Confirm the code
async function confirm(req, res) {
  const { code } = req.body;
  const user = await prisma.user.findUnique({ where: { id: req.user.sub } });
  if (!user) return res.status(404).json({ error: 'not_found' });
  if (user.emailVerifiedAt) return res.json({ ok: true, alreadyVerified: true });

  const verification = await prisma.emailVerification.findFirst({
    where: {
      userId: user.id,
      tokenHash: hashCode(code),
      usedAt: null,
      expiresAt: { gt: new Date() },
    },
  });
  if (!verification) return res.status(400).json({ error: 'invalid_code' });

  await prisma.$transaction([
    prisma.user.update({
      where: { id: user.id },
      data: { emailVerifiedAt: new Date() },
    }),
    prisma.emailVerification.update({
      where: { id: verification.id },
      data: { usedAt: new Date() },
    }),
    prisma.emailVerification.updateMany({
      where: { userId: user.id, usedAt: null },
      data: { usedAt: new Date() },
    }),
  ]);

  return res.json({ ok: true });
}

module.exports = { sendVerificationCode, requestCode, confirm };
