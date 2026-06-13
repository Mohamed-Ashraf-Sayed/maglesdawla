const fs = require('fs');
const path = require('path');
const nodemailer = require('nodemailer');
const env = require('../config/env');

let transporter = null;

function getTransporter() {
  if (transporter) return transporter;
  if (!env.smtp.host || !env.smtp.user || !env.smtp.pass) return null;

  transporter = nodemailer.createTransport({
    host: env.smtp.host,
    port: env.smtp.port,
    secure: env.smtp.secure,
    auth: {
      user: env.smtp.user,
      pass: env.smtp.pass,
    },
  });
  // Verify async (non-blocking)
  transporter.verify().then(
    () => console.log('[smtp] connected via', env.smtp.host),
    (err) => console.error('[smtp] verify failed:', err.message),
  );
  return transporter;
}

function logToFile(payload) {
  const line = JSON.stringify({ ts: new Date().toISOString(), ...payload }) + '\n';
  console.log('[email]', line.trim());
  try {
    const file = path.join(env.upload.dir || './uploads', '..', 'sent-emails.log');
    fs.appendFileSync(file, line);
  } catch (_) {}
}

async function sendEmail({ to, subject, html, text, type, code }) {
  const t = getTransporter();
  if (!t) {
    // Fallback: log only (SMTP not configured)
    logToFile({ type, to, subject, code, text });
    return { logged: true };
  }

  try {
    const info = await t.sendMail({
      from: `"${env.smtp.fromName}" <${env.smtp.from}>`,
      to,
      subject,
      text,
      html,
    });
    logToFile({ type, to, subject, code, messageId: info.messageId });
    return { sent: true, messageId: info.messageId };
  } catch (err) {
    console.error('[smtp] send failed:', err.message);
    logToFile({ type, to, subject, code, error: err.message });
    return { error: err.message };
  }
}

function passwordResetTemplate(code) {
  return {
    subject: 'كود استعادة كلمة المرور - نادي قضاة مجلس الدولة',
    text: `كود استعادة كلمة المرور: ${code}\n\nصالح لمدة 15 دقيقة.\nلو ما طلبتش الكود ده، تجاهل الإيميل.\n\nنادي قضاة مجلس الدولة`,
    html: `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head><meta charset="UTF-8"><title>استعادة كلمة المرور</title></head>
<body style="font-family:Tahoma,Arial,sans-serif;background:#f7f8fa;margin:0;padding:0;direction:rtl;">
  <div style="max-width:520px;margin:0 auto;padding:32px 16px;">
    <div style="background:white;border-radius:16px;padding:32px;box-shadow:0 2px 8px rgba(0,0,0,0.04);">
      <h2 style="color:#0A3D62;margin:0 0 8px;border-bottom:3px solid #C9A961;padding-bottom:12px;">استعادة كلمة المرور</h2>
      <p style="color:#444;line-height:1.7;">استخدم الكود التالي لإعادة تعيين كلمة المرور:</p>
      <div style="text-align:center;margin:24px 0;">
        <div style="display:inline-block;background:#0A3D62;color:white;padding:18px 40px;border-radius:12px;font-size:32px;font-weight:900;letter-spacing:8px;direction:ltr;">${code}</div>
      </div>
      <p style="color:#6B7280;font-size:13px;line-height:1.7;">
        الكود صالح لمدة <strong>15 دقيقة</strong>.<br>
        لو ما طلبتش الكود ده، تجاهل الإيميل وكلمة المرور هتفضل آمنة.
      </p>
      <hr style="border:none;border-top:1px solid #E5E7EB;margin:24px 0;">
      <p style="color:#6B7280;font-size:12px;text-align:center;margin:0;">نادي قضاة مجلس الدولة</p>
    </div>
  </div>
</body>
</html>`,
  };
}

function verificationTemplate(code) {
  return {
    subject: 'تأكيد البريد الإلكتروني - نادي قضاة مجلس الدولة',
    text: `كود تأكيد البريد الإلكتروني: ${code}\n\nصالح لمدة 30 دقيقة.\n\nنادي قضاة مجلس الدولة`,
    html: `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head><meta charset="UTF-8"><title>تأكيد البريد الإلكتروني</title></head>
<body style="font-family:Tahoma,Arial,sans-serif;background:#f7f8fa;margin:0;padding:0;direction:rtl;">
  <div style="max-width:520px;margin:0 auto;padding:32px 16px;">
    <div style="background:white;border-radius:16px;padding:32px;box-shadow:0 2px 8px rgba(0,0,0,0.04);">
      <h2 style="color:#0A3D62;margin:0 0 8px;border-bottom:3px solid #C9A961;padding-bottom:12px;">تأكيد البريد الإلكتروني</h2>
      <p style="color:#444;line-height:1.7;">مرحبًا بك في نادي قضاة مجلس الدولة.<br>استخدم الكود التالي لتأكيد بريدك الإلكتروني:</p>
      <div style="text-align:center;margin:24px 0;">
        <div style="display:inline-block;background:#C9A961;color:white;padding:18px 40px;border-radius:12px;font-size:32px;font-weight:900;letter-spacing:8px;direction:ltr;">${code}</div>
      </div>
      <p style="color:#6B7280;font-size:13px;line-height:1.7;">
        الكود صالح لمدة <strong>30 دقيقة</strong>.<br>
        بعد التأكيد، سيتم مراجعة طلبك من إدارة النادي.
      </p>
      <hr style="border:none;border-top:1px solid #E5E7EB;margin:24px 0;">
      <p style="color:#6B7280;font-size:12px;text-align:center;margin:0;">نادي قضاة مجلس الدولة</p>
    </div>
  </div>
</body>
</html>`,
  };
}

async function sendPasswordResetCode(to, code) {
  const tpl = passwordResetTemplate(code);
  return sendEmail({ to, ...tpl, type: 'password_reset', code });
}

async function sendVerificationCode(to, code) {
  const tpl = verificationTemplate(code);
  return sendEmail({ to, ...tpl, type: 'email_verification', code });
}

module.exports = { sendPasswordResetCode, sendVerificationCode };
