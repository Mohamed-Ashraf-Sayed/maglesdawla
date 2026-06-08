# المرحلة 3: نسيت كلمة المرور

## الهدف
السماح للأعضاء استعادة كلمة المرور من غير الاتصال بالإدارة.

## الباك إند

### 3.1 جدول جديد: `password_resets`
[backend/prisma/schema.prisma](../backend/prisma/schema.prisma)

كل طلب reset يخزن:
- `tokenHash` - SHA256 للكود (مش الكود الخام)
- `expiresAt` - 15 دقيقة
- `usedAt` - متى استخدم

### 3.2 خدمة الإيميل (stub)
[backend/src/services/email.service.js](../backend/src/services/email.service.js)

دلوقتي بس بيكتب في log file. لاحقًا نستبدله بـ SMTP/SendGrid.

### 3.3 Controller
[backend/src/controllers/password.controller.js](../backend/src/controllers/password.controller.js)

3 خطوات:
1. **`POST /api/password/request`** - يبعت كود 6 أرقام
2. **`POST /api/password/verify`** - يتحقق من الكود (للتجربة)
3. **`POST /api/password/reset`** - يحدّث الباسورد ويلغي كل الـ sessions

### 3.4 حماية ضد Email Enumeration
الـ request دائمًا يرجع نفس الرسالة `if_email_exists_code_sent` - مهاجم مش يعرف الإيميل موجود ولا لأ.

### 3.5 Throttling
- 6 طلبات request كل 15 دقيقة لكل IP
- 3 أكواد active في الساعة لكل user
- 20 verify/reset كل 15 دقيقة

### 3.6 الأمان
- الكود مخزن SHA256 (لو DB اتسرب لا يمكن استخدامه)
- بعد reset ناجح: كل الـ refresh tokens بتنلغي + كل الأكواد التانية بتنلغي

## الموبايل

### 3.7 شاشة Forgot Password
[mobile/lib/features/auth/screens/forgot_password_screen.dart](../mobile/lib/features/auth/screens/forgot_password_screen.dart)

3 خطوات بـ AnimatedSwitcher:
1. **الإيميل** - أدخل بريدك
2. **الكود** - 6 خانات مع تنسيق جميل
3. **الباسورد الجديد** - مع تأكيد

### 3.8 Validation
- إيميل: لازم يحتوي @
- كود: 6 أرقام بالظبط (digitsOnly)
- باسورد: 8+ حروف + حرف + رقم
- تأكيد الباسورد لازم يطابق

### 3.9 لينك من شاشة Login
[login_screen.dart](../mobile/lib/features/auth/screens/login_screen.dart)

زرار "نسيت كلمة المرور؟" تحت زرار التسجيل.

### 3.10 Router Update
- `/forgot-password` متاحة بدون auth
- في الـ redirect logic: تعتبر `isAuthRoute`

## الاختبار (تم - والكل نجح ✅)

```bash
# 1. Request - نفس الرد للإيميل الموجود وغير الموجود
curl -X POST $API/password/request -d '{"email":"x@y.com"}'
# → {"ok":true,"message":"if_email_exists_code_sent"}

# 2. الكود في الـ logs (development)
docker logs qodah-api | grep password_reset

# 3. Verify
curl -X POST $API/password/verify -d '{"email":"...","code":"123456"}'

# 4. Reset (يلغي كل sessions تلقائيًا)
curl -X POST $API/password/reset -d '{"email":"...","code":"123456","newPassword":"New@2026"}'

# 5. Login بالباسورد الجديد - يشتغل
```

## الحالة
✅ مكتمل ومنشور

## ملاحظة للمستقبل
لما نضبط SMTP/SendGrid، استبدل `email.service.js` بإرسال حقيقي. الـ controllers مش هتتغير.
