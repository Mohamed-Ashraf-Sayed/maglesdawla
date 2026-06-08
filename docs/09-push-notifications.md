# المرحلة 9: FCM Push Notifications

## الوضع الحالي
الـ push notifications تحتاج خطوات يدوية في Firebase Console.
الكود جاهز للتفعيل (commented) لكن بيشتغل من غير push دلوقتي.

## ما هو موجود فعلاً

### الباك إند (جاهز - من المرحلة الأولى)
[backend/src/services/notification.service.js](../backend/src/services/notification.service.js)

- `notifyUser(userId, ...)` - يخزن الإشعار في DB + يبعت push (لو FCM متفعل)
- `broadcast(...)` - إشعار جماعي
- `firebase-admin` SDK installed
- Endpoints: `/api/notifications/devices` (تسجيل token)

### الموبايل
- `flutter_local_notifications`, `firebase_messaging`, `firebase_core` معلّقة في pubspec
- [push_service.dart](../mobile/lib/data/services/push_service.dart) - scaffold كامل (commented)

## خطوات التفعيل (لما تكون جاهز)

### 1. أنشئ مشروع Firebase
1. https://console.firebase.google.com
2. Add Project → اسم المشروع: "qodah" أو زيه
3. أضف iOS app:
   - Bundle ID: نفس اللي في الـ project
   - حمّل `GoogleService-Info.plist`
4. أضف Android app:
   - Package: `com.qodah.qodah`
   - حمّل `google-services.json`

### 2. ضع الملفات في الموبايل
```bash
mv ~/Downloads/GoogleService-Info.plist mobile/ios/Runner/
mv ~/Downloads/google-services.json mobile/android/app/
```

### 3. فعّل الـ packages في pubspec
```yaml
firebase_core: ^2.27.0
firebase_messaging: ^14.7.20
flutter_local_notifications: ^16.3.2
```

### 4. شغّل
```bash
cd mobile
flutter pub get
cd ios && pod install
flutter run
```

### 5. للسيرفر
1. Firebase Console → Project Settings → Service Accounts
2. Generate new private key (JSON)
3. ارفعه على VPS:
   ```bash
   scp firebase-key.json root@72.60.116.112:/root/qodah/secrets/firebase.json
   ```
4. حدّث `.env`:
   ```
   FIREBASE_SERVICE_ACCOUNT=/app/secrets/firebase.json
   ```
5. حدّث `docker-compose.yml` يـ mount الملف:
   ```yaml
   volumes:
     - ./secrets/firebase.json:/app/secrets/firebase.json:ro
   ```
6. Restart: `docker compose up -d`

### 6. فعّل الكود في push_service.dart
شيل الـ `/* */` comments في [push_service.dart](../mobile/lib/data/services/push_service.dart).

### 7. استدعِ `setup()` بعد الـ login
في `auth_controller.dart`، بعد ناجح login:
```dart
await ref.read(pushServiceProvider).setup();
```

## الاختبار
بعد التفعيل، أضف عضو جديد:
- العضو يفتح الأبلكيشن لأول مرة → permission popup
- يقبل → token مسجّل في السيرفر
- الأدمن يرسل broadcast → الإشعار يوصل

## بدائل (لو مش هتعمل Firebase)
- **OneSignal** - مجاني لـ 10k subscribers
- **Pushwoosh** - free tier
- **APNs/FCM مباشر** - أصعب
- **Polling** بسيط - الأبلكيشن يسأل السيرفر كل دقيقة (ضعيف لكنه شغال)

## الحالة
🟡 الكود جاهز - منتظر إعداد Firebase

## التكلفة
- Firebase Cloud Messaging: **مجاني** (أي عدد رسائل)
- لازم Apple Developer ($99/سنة) لـ APNs على iOS
