require('dotenv').config();

const isProd = process.env.NODE_ENV === 'production';
const required = [
  'DATABASE_URL',
  'JWT_ACCESS_SECRET',
  'JWT_REFRESH_SECRET',
  'ENCRYPTION_KEY',
];

const missing = required.filter((k) => !process.env[k]);
if (missing.length) {
  if (isProd) {
    console.error(`[env] FATAL: missing required env vars in production: ${missing.join(', ')}`);
    process.exit(1);
  } else {
    console.warn(`[env] missing in dev (using insecure defaults): ${missing.join(', ')}`);
  }
}

// Validate ENCRYPTION_KEY is not all zeros / too weak
const encKey = process.env.ENCRYPTION_KEY || '';
if (isProd) {
  if (!/^[0-9a-f]{64}$/i.test(encKey) || /^0+$/.test(encKey)) {
    console.error('[env] FATAL: ENCRYPTION_KEY must be 64 hex chars and non-trivial');
    process.exit(1);
  }
  if (process.env.JWT_ACCESS_SECRET && process.env.JWT_ACCESS_SECRET.length < 32) {
    console.error('[env] FATAL: JWT_ACCESS_SECRET too short (need 32+ chars)');
    process.exit(1);
  }
  if (process.env.JWT_REFRESH_SECRET && process.env.JWT_REFRESH_SECRET.length < 32) {
    console.error('[env] FATAL: JWT_REFRESH_SECRET too short (need 32+ chars)');
    process.exit(1);
  }
}

module.exports = {
  port: parseInt(process.env.PORT || '4000', 10),
  nodeEnv: process.env.NODE_ENV || 'development',
  isProd,
  jwt: {
    accessSecret: process.env.JWT_ACCESS_SECRET || 'dev-access-only-not-for-production',
    refreshSecret: process.env.JWT_REFRESH_SECRET || 'dev-refresh-only-not-for-production',
    accessExpires: process.env.JWT_ACCESS_EXPIRES || '15m',
    refreshExpires: process.env.JWT_REFRESH_EXPIRES || '30d',
  },
  encryptionKey: encKey || '0'.repeat(64),
  upload: {
    dir: process.env.UPLOAD_DIR || './uploads',
    maxSizeMb: parseInt(process.env.MAX_UPLOAD_SIZE_MB || '5', 10),
    maxPdfSizeMb: parseInt(process.env.MAX_PDF_SIZE_MB || '25', 10),
  },
  onesignal: {
    appId: process.env.ONESIGNAL_APP_ID || '',
    restApiKey: process.env.ONESIGNAL_REST_API_KEY || '',
  },
  smtp: {
    host: process.env.SMTP_HOST || '',
    port: parseInt(process.env.SMTP_PORT || '465', 10),
    secure: (process.env.SMTP_SECURE || 'true') === 'true',
    user: process.env.SMTP_USER || '',
    pass: process.env.SMTP_PASS || '',
    from: process.env.SMTP_FROM || process.env.SMTP_USER || 'no-reply@etqanly.com',
    fromName: process.env.SMTP_FROM_NAME || 'نادي قضاة مجلس الدولة',
  },
  corsOrigin: process.env.CORS_ORIGIN || '*',
};
