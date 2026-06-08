# المرحلة 6: Privacy Policy + Terms

## الهدف
متطلب إجباري لـ App Store و Google Play - وثائق قانونية للمستخدم.

## الباك إند

### 6.1 Public legal pages
[backend/src/routes/legal.routes.js](../backend/src/routes/legal.routes.js)

Endpoints **بدون auth** (عشان Apple/Google يقدروا يصلوها):
- `GET /legal/privacy` → HTML page
- `GET /legal/terms` → HTML page
- `GET /legal/privacy.json` → markdown content للموبايل
- `GET /legal/terms.json` → markdown content للموبايل

### 6.2 المحتوى
ملفات في [backend/src/legal/](../backend/src/legal/):
- `privacy.md` و `privacy.html` - سياسة الخصوصية بالعربي
- `terms.md` و `terms.html` - شروط الاستخدام بالعربي

تغطي:
- البيانات اللي بنجمعها وكيف بنستخدمها
- حقوق المستخدم (الاطلاع، التعديل، الحذف)
- حماية البيانات والتشفير
- الجهات اللي بنشاركها معاهم
- التواصل والشكاوى

## الموبايل

### 6.3 شاشة LegalScreen
[mobile/lib/features/profile/screens/legal_screen.dart](../mobile/lib/features/profile/screens/legal_screen.dart)

- Lightweight markdown renderer (بدون package زيادة)
- يدعم: H1/H2/H3, **bold**, bullet lists, dividers
- زرار "افتح في المتصفح" للنسخة HTML الكاملة
- Loading + error states

### 6.4 لينكات في Profile
[profile_screen.dart](../mobile/lib/features/profile/screens/profile_screen.dart)
- "سياسة الخصوصية"
- "شروط الاستخدام"

### 6.5 Consent في Register
[register_screen.dart](../mobile/lib/features/auth/screens/register_screen.dart)

تحت زرار التسجيل: "بالتسجيل، أنت توافق على [شروط الاستخدام] و [سياسة الخصوصية]" - مهم لـ Apple.

### 6.6 Routes متاحة بدون auth
الـ router redirect بيسمح بـ `/legal/*` لأي حد (مسجل أو لأ).

## URLs للستور

عند تقديم الأبلكيشن لـ App Store / Play Store، استخدم:
- **Privacy Policy URL:** `https://judges.etqanly.com/legal/privacy`
- **Terms URL:** `https://judges.etqanly.com/legal/terms`

## الاختبار

```bash
# 1. Privacy page (public)
curl https://judges.etqanly.com/legal/privacy
# → HTML

curl https://judges.etqanly.com/legal/privacy.json
# → {"content":"# سياسة الخصوصية..."}

# 2. Terms
curl https://judges.etqanly.com/legal/terms
```

## ملاحظات
- المحتوى مكتوب بالعربي يناسب نادي قضاة بني سويف
- يحتاج مراجعة من محامي قبل الإصدار الرسمي
- الإيميلات في الوثيقة (privacy@etqanly.com, support@etqanly.com) لازم تشتغل قبل النشر

## الحالة
✅ مكتمل (محتاج النشر)
