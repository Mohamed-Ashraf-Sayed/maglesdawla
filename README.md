# نادي قضاة مجلس الدولة

تطبيق موبايل لنادي قضاة مجلس الدولة — دليل الأعضاء (المستشارين) مع نظام موافقة من الأدمن، بحث وفلترة، أخبار وقرارات النادي، التعاقدات والخصومات، محادثات جماعية فورية، وإشعارات Push.

## البنية

```
maglesdawla/
├── backend/    # Node.js + Express + Prisma + PostgreSQL
└── mobile/     # Flutter (iOS + Android)
```

## التشغيل السريع

### الباك إند

```bash
cd backend
cp .env.example .env
# اضبط DATABASE_URL والـ JWT secrets

npm install
npx prisma migrate deploy
npm run seed   # ينشئ admin@maglesdawla.local / Admin@12345
npm run dev
# السيرفر شغّال على http://localhost:4000
```

### الموبايل

```bash
cd mobile
flutter pub get
flutter run    # على Android Emulator يستخدم http://10.0.2.2:4000 افتراضيًا

# لو على iOS Simulator أو جهاز فعلي:
flutter run --dart-define=API_BASE_URL=http://YOUR-HOST-IP:4000
```

## Stack

- **Backend:** Node.js, Express, Prisma, PostgreSQL, JWT, Multer, Socket.io, OneSignal
- **Mobile:** Flutter, Riverpod, go_router, Dio, secure_storage, socket_io_client, onesignal_flutter

## الفيتشرز

- تسجيل عضو جديد بموافقة الأدمن
- دليل أعضاء بالبحث والفلترة (المحافظة، الدرجة الوظيفية، التخصص)
- بطاقة عضو فيها كل البيانات + اتصال/واتساب/إيميل
- تعديل البروفايل ورفع صورة + قفل التطبيق بالبصمة
- أخبار وقرارات النادي
- التعاقدات والخصومات الحصرية للأعضاء (عرض ملفات PDF)
- محادثات جماعية فورية (Socket.io) مع علامات الاستلام والقراءة ومرفقات صور/PDF
- دليل موظفي النادي بساعات العمل + تشكيل مجلس الإدارة
- الاقتراحات والشكاوى
- إشعارات داخل التطبيق + Push (OneSignal)
- لوحة إدارة داخل التطبيق (موافقة على الطلبات، إدارة الأعضاء، نشر أخبار، إنشاء مجموعات محادثة)

## Auth

JWT access token (15 دقيقة) + refresh token (30 يوم). الدخول بالرقم القومي (14 رقم) + كلمة المرور.
