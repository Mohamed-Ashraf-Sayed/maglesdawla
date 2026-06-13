require('express-async-errors');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const env = require('./config/env');

const authRoutes = require('./routes/auth.routes');
const passwordRoutes = require('./routes/password.routes');
const emailRoutes = require('./routes/email.routes');
const membersRoutes = require('./routes/members.routes');
const adminRoutes = require('./routes/admin.routes');
const newsRoutes = require('./routes/news.routes');
const notificationsRoutes = require('./routes/notifications.routes');
const contractsRoutes = require('./routes/contracts.routes');
const eventsRoutes = require('./routes/events.routes');
const suggestionsRoutes = require('./routes/suggestions.routes');
const exportRoutes = require('./routes/export.routes');
const boardRoutes = require('./routes/board.routes');
const employeesRoutes = require('./routes/employees.routes');
const chatsRoutes = require('./routes/chats.routes');
const filesRoutes = require('./routes/files.routes');
const legalRoutes = require('./routes/legal.routes');
const versionRoutes = require('./routes/version.routes');

const app = express();

app.set('trust proxy', 1);

app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors({ origin: env.corsOrigin }));
app.use(express.json({ limit: '2mb' }));
app.use(morgan(env.nodeEnv === 'development' ? 'dev' : 'combined'));

app.get('/health', (_req, res) => res.json({ ok: true, env: env.nodeEnv }));

app.use('/api/auth', authRoutes);
app.use('/api/password', passwordRoutes);
app.use('/api/email', emailRoutes);
app.use('/api/members', membersRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/news', newsRoutes);
app.use('/api/notifications', notificationsRoutes);
app.use('/api/contracts', contractsRoutes);
app.use('/api/events', eventsRoutes);
app.use('/api/suggestions', suggestionsRoutes);
app.use('/api/export', exportRoutes);
app.use('/api/board', boardRoutes);
app.use('/api/employees', employeesRoutes);
app.use('/api/chats', chatsRoutes);

// Auth-protected file serving (replaces previous static /uploads)
app.use('/api/files', filesRoutes);

// Public legal pages (privacy, terms) - no auth needed for App Store URLs
app.use('/legal', legalRoutes);

// Public version endpoint for force-update checks
app.use('/api/version', versionRoutes);

app.use((req, res) => res.status(404).json({ error: 'not_found' }));

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, _next) => {
  // Prisma known errors
  if (err && err.code) {
    if (err.code === 'P2025') return res.status(404).json({ error: 'not_found' });
    if (err.code === 'P2002') return res.status(409).json({ error: 'duplicate' });
    if (err.code === 'P2023') return res.status(400).json({ error: 'invalid_id' });
  }
  if (err.code === 'LIMIT_FILE_SIZE') return res.status(413).json({ error: 'file_too_large' });
  if (err.message === 'invalid_image_type') return res.status(400).json({ error: 'invalid_image_type' });
  if (err.message === 'invalid_pdf_type') return res.status(400).json({ error: 'invalid_pdf_type' });
  console.error('[error]', err);
  res.status(500).json({ error: 'server_error' });
});

if (require.main === module) {
  const http = require('http');
  const { initIo } = require('./realtime/io');
  const server = http.createServer(app);
  initIo(server);
  server.listen(env.port, () => {
    console.log(`[maglesdawla] listening on :${env.port} (${env.nodeEnv})`);
  });
}

module.exports = app;
