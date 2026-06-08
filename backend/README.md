# Qodah Backend

API لأبلكيشن نادي القضاة - Node.js + Express + Prisma + PostgreSQL.

## التشغيل

```bash
cp .env.example .env
# عدّل DATABASE_URL والـ secrets

npm install
npx prisma migrate dev --name init
npm run seed       # ينشئ أدمن افتراضي: admin@qodah.local / Admin@12345
npm run dev
```

السيرفر شغّال على `http://localhost:4000`.

## Endpoints رئيسية

- `POST /api/auth/register` - تسجيل عضو (يدخل PENDING)
- `POST /api/auth/login` - دخول
- `POST /api/auth/refresh`
- `GET /api/auth/me`

- `GET /api/members?q=&governorate=&judicialRank=&specialization=&page=1&limit=20`
- `GET /api/members/:id`
- `GET /api/members/me`
- `PATCH /api/members/me`
- `POST /api/members/me/photo` (multipart `photo`)
- `GET /api/members/filters`

- `GET /api/admin/pending`
- `POST /api/admin/members/:id/approve`
- `POST /api/admin/members/:id/reject`
- `POST /api/admin/notifications/broadcast`

- `GET /api/news` / `POST /api/news` (admin)

- `GET /api/export/members/pdf`
- `GET /api/export/members/:id/pdf`

- `POST /api/notifications/devices` { token, platform: IOS|ANDROID }
- `GET /api/notifications`

## Auth

JWT في Header: `Authorization: Bearer <accessToken>`. الـ refresh token عمره 30 يوم.
