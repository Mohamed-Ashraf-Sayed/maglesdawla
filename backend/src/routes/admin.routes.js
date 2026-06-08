const express = require('express');
const { body } = require('express-validator');
const ctrl = require('../controllers/admin.controller');
const { authenticate, requireRole } = require('../middleware/auth');
const { validate, validateUuidParam } = require('../middleware/validate');

const router = express.Router();

router.use(authenticate, requireRole('ADMIN', 'SUPER_ADMIN'));

router.get('/stats', ctrl.stats);
router.get('/users', ctrl.listAll);
router.get('/pending', ctrl.pendingList);
router.get('/suspended', ctrl.suspendedList);
router.get('/members/:id/logs', validateUuidParam, ctrl.memberLogs);
router.get('/logs', ctrl.allLogs);

// Password reset requests
router.get('/reset-requests', ctrl.resetRequestsList);
router.get('/reset-requests/count', ctrl.resetRequestPendingCount);
router.post('/reset-requests/:id/approve', validateUuidParam, ctrl.approveResetRequest);
router.post('/reset-requests/:id/reject', validateUuidParam, ctrl.rejectResetRequest);
router.post('/members/:id/approve', validateUuidParam, ctrl.approve);
router.post('/members/:id/reject', validateUuidParam, ctrl.reject);
router.post('/members/:id/suspend', validateUuidParam, ctrl.suspend);
router.post('/members/:id/reactivate', validateUuidParam, ctrl.reactivate);
router.patch('/members/:id', validateUuidParam, ctrl.updateMember);
router.delete('/members/:id', validateUuidParam, ctrl.deleteMember);
router.post(
  '/members/:id/set-password',
  validateUuidParam,
  [
    body('newPassword')
      .isString()
      .isLength({ min: 8, max: 128 })
      .matches(/[a-zA-Z]/)
      .matches(/\d/),
  ],
  validate,
  ctrl.setMemberPassword,
);

router.post(
  '/notifications/broadcast',
  [
    body('title').isString().trim().isLength({ min: 1, max: 200 }),
    body('body').isString().trim().isLength({ min: 1, max: 1000 }),
  ],
  validate,
  ctrl.broadcast,
);

module.exports = router;
