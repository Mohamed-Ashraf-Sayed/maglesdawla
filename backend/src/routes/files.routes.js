const express = require('express');
const path = require('path');
const fs = require('fs');
const { authenticate, requireApproved } = require('../middleware/auth');
const env = require('../config/env');

const router = express.Router();

// Files require authenticated + approved members
router.get('/:filename', authenticate, requireApproved, (req, res) => {
  const { filename } = req.params;

  // Prevent path traversal: only allow safe characters
  if (!/^[a-zA-Z0-9._-]+$/.test(filename)) {
    return res.status(400).json({ error: 'invalid_filename' });
  }

  const filePath = path.resolve(env.upload.dir, filename);
  const uploadDir = path.resolve(env.upload.dir);

  // Ensure resolved path is within upload dir
  if (!filePath.startsWith(uploadDir + path.sep) && filePath !== uploadDir) {
    return res.status(400).json({ error: 'invalid_filename' });
  }

  if (!fs.existsSync(filePath)) {
    return res.status(404).json({ error: 'not_found' });
  }

  // Set proper content type by extension
  const ext = path.extname(filename).toLowerCase();
  const contentTypes = {
    '.pdf': 'application/pdf',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.png': 'image/png',
    '.webp': 'image/webp',
    '.heic': 'image/heic',
    '.heif': 'image/heif',
    '.gif': 'image/gif',
  };
  if (contentTypes[ext]) {
    res.setHeader('Content-Type', contentTypes[ext]);
  }

  // Cache control - private since auth-protected
  res.setHeader('Cache-Control', 'private, max-age=3600');
  res.sendFile(filePath);
});

module.exports = router;
