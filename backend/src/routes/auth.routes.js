const express = require('express');
const { body } = require('express-validator');
const rateLimit = require('express-rate-limit');
const ctrl = require('../controllers/auth.controller');
const { authenticate } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const upload = require('../middleware/upload');

const router = express.Router();

// Stricter limit for sensitive auth flows
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'too_many_attempts' },
});

const refreshLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 60,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'too_many_attempts' },
});

const passwordValidator = body('password')
  .isString()
  .isLength({ min: 8, max: 128 })
  .withMessage('password_min_8')
  .matches(/[a-zA-Z]/)
  .withMessage('password_needs_letter')
  .matches(/\d/)
  .withMessage('password_needs_number');

router.post(
  '/register',
  authLimiter,
  upload.fields([
    { name: 'idFront', maxCount: 1 },
    { name: 'idBack', maxCount: 1 },
    { name: 'membershipCard', maxCount: 1 },
    { name: 'profilePhoto', maxCount: 1 },
  ]),
  upload.verifyImagesMagicBytes,
  [
    body('nationalId').isString().trim().matches(/^\d{14}$/),
    passwordValidator,
    body('fullNameAr')
      .isString()
      .trim()
      .isLength({ min: 1, max: 200 })
      .custom((value) => {
        const words = String(value).trim().split(/\s+/).filter(Boolean);
        if (words.length < 4) throw new Error('full_name_must_be_4_words');
        return true;
      }),
    body('judicialRank').isString().trim().isLength({ min: 1, max: 100 }),
    body('mobile').isString().trim().isLength({ min: 7, max: 30 }),
    body('whatsapp').isString().trim().isLength({ min: 7, max: 30 }),
  ],
  validate,
  ctrl.register
);

router.post(
  '/login',
  authLimiter,
  [
    body('email').optional().isEmail().normalizeEmail(),
    body('nationalId').optional().isString().trim().matches(/^\d{8,16}$/),
    body('password').isString().notEmpty(),
  ],
  validate,
  ctrl.login
);

router.post('/refresh', refreshLimiter, ctrl.refresh);
router.post('/logout', ctrl.logout);
router.get('/me', authenticate, ctrl.me);

router.delete(
  '/me',
  authenticate,
  [body('password').isString().notEmpty()],
  validate,
  ctrl.deleteAccount,
);

module.exports = router;
