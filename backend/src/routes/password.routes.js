const express = require('express');
const { body, query } = require('express-validator');
const rateLimit = require('express-rate-limit');
const ctrl = require('../controllers/password.controller');
const { validate } = require('../middleware/validate');

const router = express.Router();

const requestLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 6,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'too_many_attempts' },
});

const verifyLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'too_many_attempts' },
});

router.post(
  '/request',
  requestLimiter,
  [body('email').isEmail().normalizeEmail()],
  validate,
  ctrl.requestReset,
);

router.post(
  '/verify',
  verifyLimiter,
  [
    body('email').isEmail().normalizeEmail(),
    body('code').isString().isLength({ min: 6, max: 6 }),
  ],
  validate,
  ctrl.verifyCode,
);

router.post(
  '/reset',
  verifyLimiter,
  [
    body('email').isEmail().normalizeEmail(),
    body('code').isString().isLength({ min: 6, max: 6 }),
    body('newPassword')
      .isString()
      .isLength({ min: 8, max: 128 })
      .matches(/[a-zA-Z]/)
      .matches(/\d/),
  ],
  validate,
  ctrl.resetPassword,
);

// --- Admin-mediated reset by national ID + registered mobile ---

router.post(
  '/request-by-id',
  requestLimiter,
  [
    body('nationalId').isString().trim().matches(/^\d{14}$/),
    body('mobile').isString().trim().isLength({ min: 7, max: 30 }),
    body('fullName')
      .isString()
      .trim()
      .isLength({ min: 1, max: 200 })
      .custom((value) => {
        const words = String(value).trim().split(/\s+/).filter(Boolean);
        if (words.length < 4) throw new Error('full_name_must_be_4_words');
        return true;
      }),
  ],
  validate,
  ctrl.requestResetByNationalId,
);

router.get(
  '/request-status',
  verifyLimiter,
  [
    query('nationalId').isString().trim().matches(/^\d{14}$/),
    query('mobile').isString().trim().isLength({ min: 7, max: 30 }),
  ],
  validate,
  ctrl.resetRequestStatus,
);

router.post(
  '/reset-by-approval',
  verifyLimiter,
  [
    body('nationalId').isString().trim().matches(/^\d{14}$/),
    body('mobile').isString().trim().isLength({ min: 7, max: 30 }),
    body('newPassword')
      .isString()
      .isLength({ min: 8, max: 128 })
      .matches(/[a-zA-Z]/)
      .matches(/\d/),
  ],
  validate,
  ctrl.resetByApproval,
);

module.exports = router;
