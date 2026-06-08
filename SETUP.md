# نادي قضاة مجلس الدولة — دليل المشروع

تطبيق دليل أعضاء (Flutter + Node/Express + PostgreSQL). اتعمل بنسخ مشروع qodah (نادي قضاة بني سويف) وإعادة علامة كاملة. **مشروع مستقل تماماً** — qodah مش بيتأثر بأي تعديل هنا.

## البنية
- `mobile/` — تطبيق Flutter (Riverpod + go_router + dio)
- `backend/` — Node/Express + Prisma + PostgreSQL
- `docker-compose.yml` — ستاك السيرفر (db + backend)

## الهوية
| | القيمة |
|---|---|
| الاسم | نادي قضاة مجلس الدولة |
| Android applicationId | `com.maglesdawla.app` |
| iOS bundle id | `com.maglesdawla.app` |
| Flutter package | `maglesdawla` |
| النسخة | `1.0.0+1` |
| API URL | `https://maglesdawla.etqanly.com` |

## تشغيل الموبايل
```bash
cd mobile
flutter pub get
flutter run          # بيتصل بالباك إند المباشر (maglesdawla.etqanly.com) افتراضياً
```
- لتوجيهه لباك إند محلي: `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000` (للإميوليتر).
- build للأندرويد: `flutter build apk --release` (بيوقّع بمفتاح في `android/key.properties`).

## تشغيل الباك إند محلياً
```bash
cd backend
npm install
# جهّز PostgreSQL محلي وأنشئ DB اسمها maglesdawla، وعدّل DATABASE_URL في .env
npx prisma db push      # يزامن الـ schema (مش migrate deploy — في schema drift، شوف تحت)
npm run seed            # ينشئ أدمن admin@maglesdawla.local / Admin@12345
npm run dev             # nodemon على :4000
```

## الإنتاج (Production)
- **السيرفر:** `root@72.61.189.130` (مشترك مع qodah — متلمسش المشاريع التانية).
- **مكان الكود:** `/root/maglesdawla` ، كونتينرات `maglesdawla-db` + `maglesdawla-api` ، host port **4001**.
- **الدومين:** `maglesdawla.etqanly.com` (HTTPS + تجديد تلقائي).
- **النشر بعد تعديل الباك إند:** انسخ الملفات المعدّلة لـ `/root/maglesdawla/backend/` ثم:
  ```bash
  cd /root/maglesdawla && docker compose up -d --build --force-recreate backend
  ```
- **تحديث APK:** `flutter build apk --release` ثم ارفعه لـ `/var/www/maglesdawla-downloads/maglesdawla.apk` على السيرفر.
- **لينك التحميل:** https://maglesdawla.etqanly.com/download/maglesdawla.apk

## بيانات الأدمن
`admin@maglesdawla.local` / `Admin@12345` — **غيّرها فوراً**.

## ⚠️ ملاحظات مهمة
- **schema drift:** الـ migrations في الريبو ناقصة (مفيش migration لـ `national_id` وغيره). استخدم `prisma db push` مش `migrate deploy` لإنشاء/مزامنة DB جديدة.
- **seed.js** محتاج حقل `whatsapp` (مضاف بالفعل).

## ناقص (TODO)
- [ ] **اللوجو/الأيقونة** — لسه placeholder (لوجو بني سويف). بدّل `mobile/assets/images/` ثم `flutter pub run flutter_launcher_icons`.
- [ ] **الإشعارات (push)** — معطّلة. أنشئ OneSignal app + Firebase جديد، وحط الـ App ID في `mobile/lib/data/services/push_service.dart` والـ keys في `.env` و `google-services.json`.
- [ ] **غيّر باسورد الأدمن**.
- [ ] **keystore مخصص** قبل Play Store (دلوقتي بيوقّع بمفتاح qodah في `android/keys/`).
