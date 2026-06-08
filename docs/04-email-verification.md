# المرحلة 4: التحقق من الإيميل

## الهدف
التأكد إن الإيميل المسجل به ملك للمستخدم فعلاً (مهم للأمان وإجراءات الستور).

## الباك إند

### 4.1 جدول جديد: `email_verifications`
نفس بنية `password_resets` (token hash + expiry + used_at).

### 4.2 حقل جديد في `users`
- `emailVerifiedAt: DateTime?` - تاريخ التأكيد

### 4.3 Controller
[backend/src/controllers/email.controller.js](../backend/src/controllers/email.controller.js)

- `sendVerificationCode(userId, email)` - exported helper
- `POST /api/email/request` - يبعت كود جديد (للمستخدم المسجل دخوله)
- `POST /api/email/confirm` - يتحقق من الكود ويسجل التأكيد

### 4.4 إرسال تلقائي عند التسجيل
بعد ما الـ register ينجح، الـ controller يستدعي `emailCtrl.sendVerificationCode` تلقائيًا.

### 4.5 publicUser محدّث
الـ user object اللي بيرجع للموبايل بقى فيه `emailVerified: bool`.

## الموبايل

### 4.6 شاشة Email Verification
[mobile/lib/features/auth/screens/email_verification_screen.dart](../mobile/lib/features/auth/screens/email_verification_screen.dart)

- 6 خانات للكود
- زرار "إعادة إرسال الكود"
- بعد التأكيد: refresh للـ user state و pop

### 4.7 CTA في شاشة الانتظار
[awaiting_screen.dart](../mobile/lib/features/auth/screens/awaiting_screen.dart)

كارت أصفر بـ "تأكد من بريدك الإلكتروني" - يظهر بس لو `!user.emailVerified`.

### 4.8 Model محدّث
`AppUser.emailVerified` field.

## الاختبار

```bash
# 1. سجل user جديد
curl -X POST $API/auth/register -d '{...}'
# الكود يطلع في الـ logs

# 2. login واستخدم الـ token
TOKEN=...

# 3. اطلب confirm
curl -X POST $API/email/confirm \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"code":"123456"}'

# 4. me() بقى يرجع emailVerified=true
curl $API/auth/me -H "Authorization: Bearer $TOKEN"
```

## الحالة
✅ مكتمل (محتاج النشر)
