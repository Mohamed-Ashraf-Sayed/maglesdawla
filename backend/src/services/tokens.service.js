const crypto = require('crypto');
const prisma = require('../config/db');
const { signAccess, signRefresh, verifyRefresh } = require('../utils/jwt');
const env = require('../config/env');

function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function tokenPayload(user) {
  return { sub: user.id, role: user.role, status: user.status, email: user.email };
}

function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    role: user.role,
    status: user.status,
    emailVerified: user.emailVerifiedAt != null,
  };
}

function refreshExpiryDate() {
  // Parse env.jwt.refreshExpires like "30d", "7d", etc.
  const match = /^(\d+)([smhd])$/.exec(env.jwt.refreshExpires);
  if (!match) {
    return new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
  }
  const num = parseInt(match[1], 10);
  const unit = match[2];
  const ms = { s: 1000, m: 60_000, h: 3_600_000, d: 86_400_000 }[unit];
  return new Date(Date.now() + num * ms);
}

async function issueTokens(user, { userAgent, ipAddress } = {}) {
  const accessToken = signAccess(tokenPayload(user));
  const tokenId = crypto.randomUUID();
  const refreshToken = signRefresh({ sub: user.id, jti: tokenId });

  await prisma.refreshToken.create({
    data: {
      id: tokenId,
      userId: user.id,
      tokenHash: hashToken(refreshToken),
      expiresAt: refreshExpiryDate(),
      userAgent: userAgent || null,
      ipAddress: ipAddress || null,
    },
  });

  return { accessToken, refreshToken, user: publicUser(user) };
}

async function rotateRefresh(rawToken, { userAgent, ipAddress } = {}) {
  let payload;
  try {
    payload = verifyRefresh(rawToken);
  } catch (e) {
    return { error: 'invalid_token' };
  }
  if (!payload.jti) {
    return { error: 'invalid_token' };
  }

  const stored = await prisma.refreshToken.findUnique({
    where: { id: payload.jti },
  });
  if (!stored || stored.tokenHash !== hashToken(rawToken)) {
    return { error: 'invalid_token' };
  }
  if (stored.revokedAt) {
    // Reuse detection: revoke entire family
    await prisma.refreshToken.updateMany({
      where: { userId: stored.userId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return { error: 'token_reused' };
  }
  if (stored.expiresAt < new Date()) {
    return { error: 'token_expired' };
  }

  const user = await prisma.user.findUnique({ where: { id: stored.userId } });
  if (!user) return { error: 'invalid_token' };
  if (user.status === 'SUSPENDED' || user.status === 'REJECTED') {
    return { error: user.status.toLowerCase() };
  }

  // Issue new pair
  const newTokenId = crypto.randomUUID();
  const accessToken = signAccess(tokenPayload(user));
  const newRefresh = signRefresh({ sub: user.id, jti: newTokenId });

  // Atomic rotation
  await prisma.$transaction([
    prisma.refreshToken.create({
      data: {
        id: newTokenId,
        userId: user.id,
        tokenHash: hashToken(newRefresh),
        expiresAt: refreshExpiryDate(),
        userAgent: userAgent || null,
        ipAddress: ipAddress || null,
      },
    }),
    prisma.refreshToken.update({
      where: { id: stored.id },
      data: { revokedAt: new Date(), replacedById: newTokenId },
    }),
  ]);

  return {
    accessToken,
    refreshToken: newRefresh,
    user: publicUser(user),
  };
}

async function revokeRefresh(rawToken) {
  if (!rawToken) return;
  let payload;
  try {
    payload = verifyRefresh(rawToken);
  } catch (e) {
    return;
  }
  if (!payload.jti) return;
  await prisma.refreshToken.updateMany({
    where: { id: payload.jti, revokedAt: null },
    data: { revokedAt: new Date() },
  }).catch(() => {});
}

async function revokeAllForUser(userId) {
  await prisma.refreshToken.updateMany({
    where: { userId, revokedAt: null },
    data: { revokedAt: new Date() },
  });
}

module.exports = {
  issueTokens,
  rotateRefresh,
  revokeRefresh,
  revokeAllForUser,
  publicUser,
  tokenPayload,
};
