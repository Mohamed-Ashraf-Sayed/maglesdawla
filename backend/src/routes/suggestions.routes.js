const express = require('express');
const ctrl = require('../controllers/suggestions.controller');
const { authenticate, requireApproved, requireRole } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');

const router = express.Router();

router.use(authenticate, requireApproved);

router.get('/me', ctrl.listMine);
router.post('/', ctrl.create);
router.get('/:id', validateUuidParam, ctrl.getOne);
router.delete('/:id', validateUuidParam, ctrl.remove);

// Admin
router.get('/', requireRole('ADMIN', 'SUPER_ADMIN'), ctrl.listAll);
router.post(
  '/:id/respond',
  requireRole('ADMIN', 'SUPER_ADMIN'),
  validateUuidParam,
  ctrl.respond,
);

module.exports = router;
