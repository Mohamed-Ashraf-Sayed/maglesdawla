# المرحلة 1: تأمين الباك إند

## الهدف
سد ثغرات أمنية أساسية في الباك إند قبل أي إصلاحات تانية.

## التغييرات

### 1.1 Async Errors
- **ملف:** [backend/src/app.js](../backend/src/app.js)
- **التغيير:** إضافة `require('express-async-errors')` في أول الملف
- **النتيجة:** أي exception في controller بقى يوصل للـ error middleware بدل ما يعمل crash

### 1.2 Env Hardening
- **ملف:** [backend/src/config/env.js](../backend/src/config/env.js)
- **التغييرات:**
  - `process.exit(1)` لو env ناقص في production
  - تحقق من `ENCRYPTION_KEY` 64 hex non-trivial
  - تحقق من JWT secrets طولها 32+ حرف
- **النتيجة:** السيرفر مش هيشتغل في prod بمفاتيح ضعيفة

### 1.3 حماية الملفات بـ Auth
- **الملفات الجديدة:** [backend/src/routes/files.routes.js](../backend/src/routes/files.routes.js)
- **التغييرات:**
  - إزالة `app.use('/uploads', express.static(...))`
  - مسار جديد محمي `/api/files/:filename` يطلب authenticate + requireApproved
  - منع path traversal بـ regex على اسم الملف
  - controllers محدّثة لإرجاع `/api/files/...` بدل `/uploads/...`
- **النتيجة:** أي حد عاوز يحمّل ملف لازم يكون عضو معتمد

### 1.4 UUID Validation
- **ملف:** [backend/src/middleware/validate.js](../backend/src/middleware/validate.js)
- **التغيير:** `validateUuidParam` middleware يستخدم `param('id').isUUID(4)`
- **مطبّق على:** كل routes فيها `/:id` (members, contracts, events, news, suggestions, admin, export)
- **النتيجة:** بدل 500 error لو الـ ID غلط، بيرجع 400 message واضح

### 1.5 Magic Bytes Verification
- **ملف:** [backend/src/middleware/upload.js](../backend/src/middleware/upload.js)
- **التغيير:** بعد رفع الملف، `file-type` package يتحقق من المحتوى الفعلي
- **مطبّق على:** photo upload + contracts + news image
- **النتيجة:** مش ينفع حد يرفع executable باسم .pdf أو .jpg

### 1.6 Rate Limiting أقوى
- **ملف:** [backend/src/routes/auth.routes.js](../backend/src/routes/auth.routes.js)
- **التغييرات:**
  - login/register: 10 req/15min (كان 30)
  - refresh: 60 req/15min (كان مفيش)
- **النتيجة:** صعب أكتر brute-force

### 1.7 Password Validator أقوى
- **التغيير:** Register endpoint يطلب الباسورد:
  - 8 حروف على الأقل
  - فيه حرف
  - فيه رقم
- **النتيجة:** باسوردز أقوى

### 1.8 Refresh يشيك حالة الـ user
- **ملف:** [backend/src/controllers/auth.controller.js](../backend/src/controllers/auth.controller.js)
- **التغيير:** لو user مُعلق/مرفوض، الـ refresh يرفض
- **النتيجة:** لو الإدارة علقت user، session ينتهي بدون انتظار 15m

### 1.9 حماية الأدمن من بعض
- **ملف:** [backend/src/controllers/admin.controller.js](../backend/src/controllers/admin.controller.js)
- **التغيير:** `requireRankAbove` يمنع admin من تعليق/حذف admin مساوٍ أو أعلى أو نفسه
- **النتيجة:** SUPER_ADMIN لا يقدر admin عادي يعلقه

### 1.10 Validation للـ broadcast
- **التغيير:** broadcast notification body يطلب title (1-200) و body (1-1000)
- **النتيجة:** مش ينفع ادمن يبعت إشعار فاضي أو طويل جدًا

### 1.11 الموبايل: حماية الصور بـ auth headers
- **ملفات جديدة:** [mobile/lib/shared/widgets/auth_image.dart](../mobile/lib/shared/widgets/auth_image.dart)
- **ملفات محدثة:**
  - [member_avatar.dart](../mobile/lib/shared/widgets/member_avatar.dart)
  - [news_screen.dart](../mobile/lib/features/news/screens/news_screen.dart)
- **التغيير:** `CachedNetworkImageProvider` يمرر `Authorization: Bearer ...` للملفات الجديدة
- **النتيجة:** الصور تتحمّل صح من المسار المحمي

### 1.12 الموبايل: PDF export يستخدم viewer داخلي
- **ملفات محدثة:**
  - [profile_screen.dart](../mobile/lib/features/profile/screens/profile_screen.dart)
  - [member_detail_screen.dart](../mobile/lib/features/directory/screens/member_detail_screen.dart)
- **التغيير:** بدل `launchUrl`، يفتح في `PdfViewerScreen` اللي بيمرر auth header
- **النتيجة:** PDF export يشتغل (كان مكسور بسبب auth)

## Migration للداتا الموجودة

سكريبت موجود في [backend/scripts/migrate-file-urls.js](../backend/scripts/migrate-file-urls.js)
يحدّث كل الـ URLs الموجودة من `/uploads/...` لـ `/api/files/...`.

## النشر

```bash
# على VPS:
cd /root/qodah
git pull   # أو rsync الكود
docker compose up -d --build backend
docker exec qodah-api node scripts/migrate-file-urls.js  # مرة واحدة
```

## الاختبار

```bash
TOKEN=$(curl -s -X POST https://judges.etqanly.com/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@qodah.local","password":"Admin@12345"}' \
  | python3 -c "import sys,json;print(json.load(sys.stdin)['accessToken'])")

# 1. القديم /uploads/* مش متاح
curl -I https://judges.etqanly.com/uploads/anything.pdf
# → 404 not_found (route مش موجود)

# 2. الجديد /api/files/* محمي
curl -I https://judges.etqanly.com/api/files/test.pdf
# → 401 unauthorized

# 3. مع الـ token وعضو معتمد
curl -I -H "Authorization: Bearer $TOKEN" \
  https://judges.etqanly.com/api/files/<existing-file>.pdf
# → 200

# 4. UUID validation
curl -X POST https://judges.etqanly.com/api/admin/members/not-a-uuid/approve \
  -H "Authorization: Bearer $TOKEN"
# → 400 invalid_id

# 5. Rate limit
for i in {1..15}; do
  curl -s -X POST https://judges.etqanly.com/api/auth/login \
    -H "Content-Type: application/json" \
    -d '{"email":"x@x.com","password":"wrong"}'
done
# → بعد 10 محاولات: too_many_attempts
```

## الحالة
✅ مكتمل (محتاج النشر على VPS)
