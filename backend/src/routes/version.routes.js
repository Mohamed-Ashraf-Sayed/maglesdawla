const express = require('express');
const router = express.Router();

// Minimum required (force update) and latest (recommended) build numbers.
// Override via env vars to push new requirements without code change.
function getInt(name, def) {
  const v = parseInt(process.env[name] || '', 10);
  return Number.isFinite(v) ? v : def;
}

router.get('/', (_req, res) => {
  res.json({
    ios: {
      minBuild: getInt('IOS_MIN_BUILD', 1),
      latestBuild: getInt('IOS_LATEST_BUILD', 1),
      latestVersion: process.env.IOS_LATEST_VERSION || '1.0.0',
      storeUrl: process.env.IOS_STORE_URL || 'https://apps.apple.com',
    },
    android: {
      minBuild: getInt('ANDROID_MIN_BUILD', 1),
      latestBuild: getInt('ANDROID_LATEST_BUILD', 1),
      latestVersion: process.env.ANDROID_LATEST_VERSION || '1.0.0',
      storeUrl: process.env.ANDROID_STORE_URL || 'https://play.google.com',
    },
    changelogAr: process.env.UPDATE_CHANGELOG_AR ||
        'تحديث جديد متاح للتطبيق. حدّث للحصول على آخر المميزات والتحسينات.',
  });
});

module.exports = router;
