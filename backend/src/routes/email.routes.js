const express = require('express');
const { body } = require('express-validator');
const rateLimit = require('express-rate-limit');
const ctrl = require('../controllers/email.controller');
const { authenticate } = require('../middleware/auth');
const { validate } = require('../middleware/validate');

const router = express.Router();

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'too_many_attempts' },
});

router.use(authenticate);

router.post('/request', limiter, ctrl.requestCode);
router.post(
  '/confirm',
  limiter,
  [body('code').isString().isLength({ min: 6, max: 6 })],
  validate,
  ctrl.confirm,
);

module.exports = router;
