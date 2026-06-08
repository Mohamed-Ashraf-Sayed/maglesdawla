# المرحلة 5: حذف الحساب (Apple Requirement)

## الهدف
السماح للمستخدم بحذف حسابه نهائيًا من داخل التطبيق - متطلب إجباري لـ App Store.

## الباك إند

### 5.1 Endpoint جديد: `DELETE /api/auth/me`
[backend/src/controllers/auth.controller.js](../backend/src/controllers/auth.controller.js)

- يطلب الـ password كتأكيد
- يمنع حذف آخر `SUPER_ADMIN` (لتجنب orphan system)
- `prisma.user.delete()` يعمل cascade على:
  - member, refreshTokens, devices, notifications
  - emailVerifications, passwordResets, suggestions

### 5.2 Schema Updates: SetNull للـ admin actions
بدل `Restrict` (default)، الجداول دي بقت `SetNull` عند حذف الـ user:
- `news.authorId`
- `events.createdById`
- `contracts.uploadedById`
- `adminLogs.adminId`

**النتيجة**: لو admin حذف حسابه، الأخبار/التعاقدات/الأحداث اللي عملها تفضل في النظام بدون اسم.

## الموبايل

### 5.3 شاشة Delete Account
[mobile/lib/features/profile/screens/delete_account_screen.dart](../mobile/lib/features/profile/screens/delete_account_screen.dart)

- تحذير واضح بـ red banner
- قائمة بكل اللي هيتحذف
- نص توضيحي عن المحتوى اللي هيفضل بدون اسم
- 2 تأكيد:
  - كلمة المرور
  - كتابة "حذف"
- زرار أحمر للتأكيد

### 5.4 لينك من Profile
[profile_screen.dart](../mobile/lib/features/profile/screens/profile_screen.dart)

تحت زرار "تسجيل خروج" مباشرة.

### 5.5 معالجة الأخطاء
- `invalid_password` → "كلمة المرور غير صحيحة"
- `last_super_admin` → "لا يمكن حذف آخر مدير عام"

## الاختبار

```bash
# 1. login
TOKEN=$(curl -X POST $API/auth/login ... | jq -r .accessToken)

# 2. delete with wrong password
curl -X DELETE $API/auth/me -H "Authorization: Bearer $TOKEN" \
  -d '{"password":"wrong"}'
# → {"error":"invalid_password"}

# 3. delete with correct password (test account, not admin)
curl -X DELETE $API/auth/me -H "Authorization: Bearer $TOKEN" \
  -d '{"password":"Test@1234"}'
# → {"ok":true}

# 4. login again - should fail
curl -X POST $API/auth/login -d '{"email":"...","password":"Test@1234"}'
# → {"error":"invalid_credentials"}
```

## الحالة
✅ مكتمل (محتاج النشر)

## للستور
هذي الميزة **إجبارية** في:
- **Apple App Store** (Guideline 5.1.1(v) منذ 2022)
- **Google Play** (recommended)
