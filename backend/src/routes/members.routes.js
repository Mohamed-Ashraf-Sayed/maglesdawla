const express = require('express');
const ctrl = require('../controllers/members.controller');
const { authenticate, requireApproved } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');
const upload = require('../middleware/upload');

const router = express.Router();

router.use(authenticate);

// "me" before /:id to avoid clashing
router.get('/me', ctrl.getMine);
router.patch('/me', requireApproved, ctrl.updateMine);
router.post(
  '/me/photo',
  requireApproved,
  upload.single('photo'),
  upload.verifyImageMagicBytes,
  ctrl.uploadPhoto,
);

router.get('/filters', requireApproved, ctrl.getFilters);
router.get('/', requireApproved, ctrl.list);
router.get('/:id', requireApproved, validateUuidParam, ctrl.getOne);

module.exports = router;
