# المرحلة 7: إصلاحات الموبايل

## الهدف
إصلاح bugs وظيفية في الموبايل، memory leaks، وتحسين UX.

## التغييرات

### 7.1 Memory Leaks - TextEditingControllers في Dialogs
**قبل:** Controllers متعملة في functions ومش متعمل dispose
**بعد:** كل dialog بقى StatefulWidget بـ proper dispose

ملفات محدّثة:
- [admin_screen.dart](../mobile/lib/features/admin/screens/admin_screen.dart) - `_RejectDialog`, `_BroadcastDialog`
- [suggestions_screen.dart](../mobile/lib/features/suggestions/screens/suggestions_screen.dart) - `_AdminResponseDialog`

### 7.2 Search Field X icon
**قبل:** الـ X مش بيظهر بعد الكتابة (الـ build مش بيتنفّذ)
**بعد:** Listener على الـ controller يعمل setState عند التغيير
- [directory_screen.dart](../mobile/lib/features/directory/screens/directory_screen.dart)

### 7.3 ProfileEdit يبعت null بدل ""
**قبل:** الحقول الفاضية بتبعت `""` فبتـ overwrite البيانات الموجودة بـ empty
**بعد:** الحقول الـ optional الفاضية بتبعت `null`، بس الـ required بتبعت text
- [profile_edit_screen.dart](../mobile/lib/features/profile/screens/profile_edit_screen.dart)

### 7.4 Member Detail بـ FutureProvider
**قبل:** `FutureBuilder` يـ refetch كل rebuild
**بعد:** `FutureProvider.autoDispose.family` يكاش النتيجة وفيه retry button عند الفشل
- [member_detail_screen.dart](../mobile/lib/features/directory/screens/member_detail_screen.dart)

### 7.5 PDF Viewer Cache
**قبل:** كل فتح يـ download جديد
**بعد:** لو الملف موجود في الـ tmp وعمره أقل من يوم، يستخدمه مباشرة
- [pdf_viewer_screen.dart](../mobile/lib/features/contracts/screens/pdf_viewer_screen.dart)
- زاد الـ timeouts (20s connect, 60s receive)

### 7.6 withOpacity → withValues
استبدلت كل `withOpacity(x)` بـ `withValues(alpha: x)` في 5 ملفات (deprecated في Flutter 3.27+).

### 7.7 Empty States بـ pull-to-refresh
- [notifications_screen.dart](../mobile/lib/features/notifications/screens/notifications_screen.dart) - الـ empty state بقى يقدر يعمل refresh

### 7.8 (سابقة) DioClient race + FormData + auth-failed
[dio_client.dart](../mobile/lib/core/network/dio_client.dart) (المرحلة 2):
- Single in-flight refresh يمنع 3 refreshes متوازية
- مش بيـ retry FormData (الـ stream اتقفل)
- بيبلّغ AuthController عند فشل refresh

### 7.9 (سابقة) Bootstrap أذكى
[auth_controller.dart](../mobile/lib/features/auth/auth_controller.dart) (المرحلة 2):
- بيشيك على `401` تحديدًا قبل ما يمسح الـ tokens
- لو الإنترنت قطع مش بيـ logout

## الحالة
✅ مكتمل (mobile-only، مفيش deploy backend جديد)
