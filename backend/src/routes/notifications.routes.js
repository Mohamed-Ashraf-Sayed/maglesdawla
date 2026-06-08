const express = require('express');
const ctrl = require('../controllers/notifications.controller');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

router.use(authenticate);

router.get('/', ctrl.list);
router.get('/unread-count', ctrl.unreadCount);
router.patch('/read-all', ctrl.markAllRead);
router.patch('/:id/read', ctrl.markRead);
router.post('/devices', ctrl.registerDevice);
router.delete('/devices', ctrl.unregisterDevice);

module.exports = router;
