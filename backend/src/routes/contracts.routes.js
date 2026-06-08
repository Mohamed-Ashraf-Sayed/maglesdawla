const express = require('express');
const ctrl = require('../controllers/contracts.controller');
const { authenticate, requireApproved, requireRole } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');
const upload = require('../middleware/upload');

const router = express.Router();

router.use(authenticate, requireApproved);

router.get('/', ctrl.list);
router.get('/:id', validateUuidParam, ctrl.getOne);

router.post(
  '/',
  requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'),
  upload.uploadPdf.single('file'),
  upload.verifyPdfMagicBytes,
  ctrl.create,
);
router.patch(
  '/:id',
  requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'),
  validateUuidParam,
  upload.uploadPdf.single('file'),
  upload.verifyPdfMagicBytes,
  ctrl.update,
);
router.delete('/:id', requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'), validateUuidParam, ctrl.remove);

module.exports = router;
