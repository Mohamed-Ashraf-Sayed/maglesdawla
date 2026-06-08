const prisma = require('../config/db');

/// Inserts an admin activity log row. Safe to await but never throws.
async function logAction(adminId, action, targetId, details) {
  try {
    await prisma.adminLog.create({
      data: {
        adminId,
        action,
        targetId: targetId || null,
        details: details || null,
      },
    });
  } catch (e) {
    // eslint-disable-next-line no-console
    console.error('[admin-log] failed to log action', action, e?.message);
  }
}

module.exports = { logAction };
