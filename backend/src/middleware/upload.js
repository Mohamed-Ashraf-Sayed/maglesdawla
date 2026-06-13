const multer = require('multer');
const path = require('path');
const fs = require('fs');
const { v4: uuid } = require('uuid');
const env = require('../config/env');

if (!fs.existsSync(env.upload.dir)) {
  fs.mkdirSync(env.upload.dir, { recursive: true });
}

// Map declared/detected mime types to a sensible file extension. Phones often
// send images with a missing or unusual extension (or none at all), so we
// derive a clean extension instead of trusting the original filename.
const MIME_EXT = {
  'image/jpeg': '.jpg',
  'image/jpg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
  'image/heic': '.heic',
  'image/heif': '.heif',
  'image/gif': '.gif',
  'application/pdf': '.pdf',
};

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, env.upload.dir),
  filename: (req, file, cb) => {
    let ext = path.extname(file.originalname || '').toLowerCase();
    // Keep only short, alphanumeric extensions; otherwise derive from mimetype.
    if (!/^\.[a-z0-9]{2,5}$/.test(ext)) {
      ext = MIME_EXT[(file.mimetype || '').toLowerCase()] || '.jpg';
    }
    cb(null, `${uuid()}${ext}`);
  },
});

// The declared mimetype is client-supplied and unreliable: Samsung/iPhone
// galleries frequently send images as HEIC/HEIF or with no type at all
// (application/octet-stream). Be permissive here and rely on the magic-byte
// check below for real validation.
const imageFilter = (req, file, cb) => {
  const mime = (file.mimetype || '').toLowerCase();
  const ok =
    mime.startsWith('image/') || mime === 'application/octet-stream' || mime === '';
  cb(ok ? null : new Error('invalid_image_type'), ok);
};

const pdfFilter = (req, file, cb) => {
  const ok = file.mimetype === 'application/pdf';
  cb(ok ? null : new Error('invalid_pdf_type'), ok);
};

const upload = multer({
  storage,
  fileFilter: imageFilter,
  limits: { fileSize: env.upload.maxSizeMb * 1024 * 1024 },
});

const uploadPdf = multer({
  storage,
  fileFilter: pdfFilter,
  limits: { fileSize: env.upload.maxPdfSizeMb * 1024 * 1024 },
});

// Chat attachments accept an image OR a PDF. Permissive declared-type filter;
// the real validation is the magic-byte check (verifyChatFile) below.
const chatFilter = (req, file, cb) => {
  const mime = (file.mimetype || '').toLowerCase();
  const ok =
    mime.startsWith('image/') ||
    mime === 'application/pdf' ||
    mime === 'application/octet-stream' ||
    mime === '';
  cb(ok ? null : new Error('invalid_file_type'), ok);
};

const uploadChat = multer({
  storage,
  fileFilter: chatFilter,
  limits: { fileSize: env.upload.maxPdfSizeMb * 1024 * 1024 },
});

// Real image content types we accept after inspecting the actual bytes.
// HEIC/HEIF included because modern Android (9+) and iOS render them natively.
const ALLOWED_IMAGE_CONTENT = [
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
  'image/gif',
];

// Rename a stored upload so its extension matches the ACTUAL detected content
// (multer's filename stage only sees the unreliable declared mimetype). Updates
// file.path/file.filename in place so controllers build a correct URL.
function fixExtension(file, mime) {
  const desired = MIME_EXT[mime];
  if (!desired) return;
  const current = path.extname(file.filename).toLowerCase();
  const jpegPair = (current === '.jpg' || current === '.jpeg') && desired === '.jpg';
  if (current === desired || jpegPair) return;
  const newName = path.basename(file.filename, current) + desired;
  const newPath = path.join(path.dirname(file.path), newName);
  try {
    fs.renameSync(file.path, newPath);
    file.path = newPath;
    file.filename = newName;
  } catch (_) {
    // Keep the original name if the rename fails; content is still valid.
  }
}

// Verify magic bytes after upload (mimetype is client-supplied and unreliable)
async function verifyImageMagicBytes(req, res, next) {
  if (!req.file) return next();
  try {
    const FileType = require('file-type');
    const type = await FileType.fromFile(req.file.path);
    if (!type || !ALLOWED_IMAGE_CONTENT.includes(type.mime)) {
      fs.unlink(req.file.path, () => {});
      return res.status(400).json({ error: 'invalid_image_content' });
    }
    fixExtension(req.file, type.mime);
    next();
  } catch (e) {
    if (req.file) fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'invalid_image_content' });
  }
}

// Same check for routes that upload several images at once via upload.fields()
// (e.g. registration: idFront/idBack/membershipCard/profilePhoto).
async function verifyImagesMagicBytes(req, res, next) {
  const files = req.files
    ? Object.values(req.files).flat().filter(Boolean)
    : [];
  if (files.length === 0) return next();
  try {
    const FileType = require('file-type');
    for (const file of files) {
      const type = await FileType.fromFile(file.path);
      if (!type || !ALLOWED_IMAGE_CONTENT.includes(type.mime)) {
        // Reject the whole request and clean up every uploaded file.
        files.forEach((f) => fs.unlink(f.path, () => {}));
        return res.status(400).json({ error: 'invalid_image_content' });
      }
      fixExtension(file, type.mime);
    }
    next();
  } catch (e) {
    files.forEach((f) => fs.unlink(f.path, () => {}));
    return res.status(400).json({ error: 'invalid_image_content' });
  }
}

async function verifyPdfMagicBytes(req, res, next) {
  if (!req.file) return next();
  try {
    const FileType = require('file-type');
    const type = await FileType.fromFile(req.file.path);
    if (!type || type.mime !== 'application/pdf') {
      fs.unlink(req.file.path, () => {});
      return res.status(400).json({ error: 'invalid_pdf_content' });
    }
    next();
  } catch (e) {
    if (req.file) fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'invalid_pdf_content' });
  }
}

// Chat attachment: detect image vs PDF from the actual bytes, reject anything
// else, and expose the kind on req.fileKind for the controller.
async function verifyChatFile(req, res, next) {
  if (!req.file) return next();
  try {
    const FileType = require('file-type');
    const type = await FileType.fromFile(req.file.path);
    if (type && ALLOWED_IMAGE_CONTENT.includes(type.mime)) {
      fixExtension(req.file, type.mime);
      req.fileKind = 'image';
      return next();
    }
    if (type && type.mime === 'application/pdf') {
      req.fileKind = 'pdf';
      return next();
    }
    fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'invalid_file_content' });
  } catch (e) {
    if (req.file) fs.unlink(req.file.path, () => {});
    return res.status(400).json({ error: 'invalid_file_content' });
  }
}

module.exports = upload;
module.exports.uploadPdf = uploadPdf;
module.exports.uploadChat = uploadChat;
module.exports.verifyImageMagicBytes = verifyImageMagicBytes;
module.exports.verifyImagesMagicBytes = verifyImagesMagicBytes;
module.exports.verifyPdfMagicBytes = verifyPdfMagicBytes;
module.exports.verifyChatFile = verifyChatFile;
