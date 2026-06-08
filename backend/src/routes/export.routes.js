const express = require('express');
const ctrl = require('../controllers/export.controller');
const { authenticate, requireApproved } = require('../middleware/auth');
const { validateUuidParam } = require('../middleware/validate');

const router = express.Router();

router.use(authenticate, requireApproved);

router.get('/members/pdf', ctrl.directoryPdf);
router.get('/members/:id/pdf', validateUuidParam, ctrl.memberPdf);

module.exports = router;
