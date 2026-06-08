const { validationResult, param } = require('express-validator');

function validate(req, res, next) {
  const errors = validationResult(req);
  if (errors.isEmpty()) return next();
  return res.status(400).json({
    error: 'validation_error',
    details: errors.array().map((e) => ({ field: e.path, msg: e.msg })),
  });
}

// Reusable param validators
const validateUuidParam = [
  param('id').isUUID(4).withMessage('invalid_id'),
  validate,
];

module.exports = { validate, validateUuidParam };
