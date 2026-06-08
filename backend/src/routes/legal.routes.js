const express = require('express');
const path = require('path');
const fs = require('fs');

const router = express.Router();

// Public legal pages - no auth required (needed for App Store URLs)
const legalDir = path.join(__dirname, '..', 'legal');

function serveDoc(filename, contentType = 'text/html; charset=utf-8') {
  return (req, res) => {
    const filePath = path.join(legalDir, filename);
    if (!fs.existsSync(filePath)) {
      return res.status(404).send('Not found');
    }
    res.setHeader('Content-Type', contentType);
    res.setHeader('Cache-Control', 'public, max-age=3600');
    fs.createReadStream(filePath).pipe(res);
  };
}

router.get('/privacy', serveDoc('privacy.html'));
router.get('/terms', serveDoc('terms.html'));
router.get('/delete-account', serveDoc('delete-account.html'));

// JSON variant for the mobile app
router.get('/privacy.json', (req, res) => {
  const filePath = path.join(legalDir, 'privacy.md');
  if (!fs.existsSync(filePath)) return res.status(404).json({ error: 'not_found' });
  res.json({ content: fs.readFileSync(filePath, 'utf-8') });
});

router.get('/terms.json', (req, res) => {
  const filePath = path.join(legalDir, 'terms.md');
  if (!fs.existsSync(filePath)) return res.status(404).json({ error: 'not_found' });
  res.json({ content: fs.readFileSync(filePath, 'utf-8') });
});

module.exports = router;
