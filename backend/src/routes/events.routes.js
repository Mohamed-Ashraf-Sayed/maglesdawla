const express = require('express');
const ctrl = require('../controllers/events.controller');
const { authenticate, requireApproved, requireRole } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');
const upload = require('../middleware/upload');

const router = express.Router();

router.use(authenticate, requireApproved);

router.get('/', ctrl.list);
router.get('/:id', validateUuidParam, ctrl.getOne);

router.post('/', requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'), ctrl.create);
router.patch('/:id', requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'), validateUuidParam, ctrl.update);
router.delete('/:id', requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'), validateUuidParam, ctrl.remove);

router.post(
  '/upload-image',
  requireRole('EDITOR', 'ADMIN', 'SUPER_ADMIN'),
  upload.single('image'),
  upload.verifyImageMagicBytes,
  (req, res) => {
    if (!req.file) return res.status(400).json({ error: 'no_file' });
    res.json({ url: `/api/files/${req.file.filename}` });
  }
);

module.exports = router;
