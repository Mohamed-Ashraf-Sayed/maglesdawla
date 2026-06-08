const { verifyAccess } = require('../utils/jwt');
const prisma = require('../config/db');

function authenticate(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'unauthorized' });
  try {
    const payload = verifyAccess(token);
    req.user = payload;
    next();
  } catch (e) {
    return res.status(401).json({ error: 'invalid_token' });
  }
}

function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user) return res.status(401).json({ error: 'unauthorized' });
    if (!roles.includes(req.user.role)) return res.status(403).json({ error: 'forbidden' });
    next();
  };
}

async function requireApproved(req, res, next) {
  if (!req.user) return res.status(401).json({ error: 'unauthorized' });
  // Fast path: the access token already carries an approved status.
  if (req.user.status === 'APPROVED') return next();
  // The token may be stale: it's issued at registration with PENDING and keeps
  // that claim until it rotates (~15m). If an admin approved the member in the
  // meantime, trust the live DB status so access takes effect immediately.
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.user.sub },
      select: { status: true },
    });
    if (user && user.status === 'APPROVED') {
      req.user.status = 'APPROVED';
      return next();
    }
    return res.status(403).json({ error: 'not_approved' });
  } catch (e) {
    return res.status(403).json({ error: 'not_approved' });
  }
}

module.exports = { authenticate, requireRole, requireApproved };
