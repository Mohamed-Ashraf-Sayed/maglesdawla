const express = require('express');
const ctrl = require('../controllers/chats.controller');
const { authenticate, requireApproved, requireRole } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');
const upload = require('../middleware/upload');

const router = express.Router();

// All chat routes require an authenticated, approved user.
router.use(authenticate, requireApproved);

const adminOnly = requireRole('ADMIN', 'SUPER_ADMIN');

// Attachment upload (image or PDF) — any group member can upload.
router.post(
  '/upload',
  upload.uploadChat.single('file'),
  upload.verifyChatFile,
  ctrl.uploadFile,
);

// Groups
router.get('/groups', ctrl.listGroups);
router.post('/groups', adminOnly, ctrl.createGroup);
router.get('/groups/:id', validateUuidParam, ctrl.getGroup);
router.patch('/groups/:id', adminOnly, validateUuidParam, ctrl.updateGroup);
router.delete('/groups/:id', adminOnly, validateUuidParam, ctrl.deleteGroup);

// Members (admin manages who is in the group)
router.post('/groups/:id/members', adminOnly, validateUuidParam, ctrl.addMembers);
router.delete('/groups/:id/members/:userId', adminOnly, validateUuidParam, ctrl.removeMember);

// Messages (any group member can read & write)
router.get('/groups/:id/messages', validateUuidParam, ctrl.listMessages);
router.post('/groups/:id/messages', validateUuidParam, ctrl.sendMessage);
router.post('/groups/:id/read', validateUuidParam, ctrl.markRead);

module.exports = router;
