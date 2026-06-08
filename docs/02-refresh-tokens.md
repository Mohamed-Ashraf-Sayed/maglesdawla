# المرحلة 2: Refresh Token Rotation + Revocation

## الهدف
حماية الـ refresh tokens بحيث لو اتسرق ينفع نلغيه، ومنع reuse، وحل race condition في الموبايل.

## الباك إند

### 2.1 جدول جديد: `refresh_tokens`
[backend/prisma/schema.prisma](../backend/prisma/schema.prisma)

كل refresh token له entry في DB فيه:
- `tokenHash` - SHA256 للـ token (مش بنخزن الـ token الخام)
- `expiresAt` - تاريخ انتهاء
- `revokedAt` - متى تم إلغاؤه
- `replacedById` - الـ token الجديد بعد rotation
- `userAgent` + `ipAddress` - للـ audit

### 2.2 خدمة Tokens
[backend/src/services/tokens.service.js](../backend/src/services/tokens.service.js) (جديد)

- `issueTokens(user)` - يصدر access + refresh + يخزن record
- `rotateRefresh(token)` - يتحقق + ينشئ pair جديد + يلغي القديم في transaction
- `revokeRefresh(token)` - logout
- `revokeAllForUser(userId)` - لو الإدارة علقت user

### 2.3 Reuse Detection
لو وصل refresh token معروف إنه `revoked` (يعني اتسرق وحد بيحاول يستخدمه)، الخدمة بتلغي **كل** الـ tokens بتاعت اليوزر تلقائيًا.

### 2.4 Endpoint جديد
- `POST /api/auth/logout` - يلغي الـ refresh token من السيرفر

## الموبايل

### 2.5 Race Condition Fix
[mobile/lib/core/network/dio_client.dart](../mobile/lib/core/network/dio_client.dart)

قبل: 3 طلبات متوازية بـ 401 → 3 refresh في نفس الوقت → اللي يلحق ينجح، الباقي يفشل.

بعد: `_refreshFuture` واحد - أي طلب يستنى عليه. كل المحاولات تستخدم نفس الـ access token الجديد.

### 2.6 Refresh Token Rotation Support
الموبايل يحفظ الـ refresh token الجديد لو السيرفر بعته (rotation).

### 2.7 No FormData Retry
لو الطلب FormData (رفع ملف)، مش هنحاول refresh + retry لأن الـ stream اتقفل. اليوزر يحاول تاني.

### 2.8 Auth Failure Callback
لما refresh يفشل نهائيًا، DioClient يبلّغ AuthController → الـ user state ينمسح → الـ router يـ redirect لـ login.

### 2.9 Server Logout
[mobile/lib/data/repositories/auth_repository.dart](../mobile/lib/data/repositories/auth_repository.dart)

`logout()` بقى يستدعي `/auth/logout` على السيرفر قبل ما يمسح الـ tokens محليًا.

### 2.10 Bootstrap بقى أذكى
[auth_controller.dart](../mobile/lib/features/auth/auth_controller.dart)

لو الإنترنت قطع وقت الـ bootstrap، مش بنمسح الـ tokens. بس الـ 401 الحقيقية بتمسحهم.

## الاختبار

```bash
# 1. login يصدر pair جديد
RESP=$(curl -s -X POST $API/auth/login -H "Content-Type: application/json" \
  -d '{"email":"admin@qodah.local","password":"Admin@12345"}')
ACCESS=$(echo $RESP | python3 -c "import sys,json;print(json.load(sys.stdin)['accessToken'])")
REFRESH=$(echo $RESP | python3 -c "import sys,json;print(json.load(sys.stdin)['refreshToken'])")

# 2. refresh يـ rotate
NEW=$(curl -s -X POST $API/auth/refresh -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$REFRESH\"}")
NEW_REFRESH=$(echo $NEW | python3 -c "import sys,json;print(json.load(sys.stdin)['refreshToken'])")
[ "$REFRESH" != "$NEW_REFRESH" ] && echo "✅ rotated"

# 3. القديم مرفوض (reuse detection)
curl -s -X POST $API/auth/refresh -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$REFRESH\"}"
# → {"error":"token_reused"} وكل tokens اليوزر بقت ملغية

# 4. logout
curl -s -X POST $API/auth/logout -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$NEW_REFRESH\"}"
# → {"ok":true}

# 5. الـ refresh اللي اتعمل logout مش بيشتغل
curl -s -X POST $API/auth/refresh -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$NEW_REFRESH\"}"
# → {"error":"invalid_token"}
```

## النشر

```bash
sshpass -p ... rsync ... /root/qodah/backend/
ssh root@... 'cd /root/qodah && docker compose up -d --build backend'
# Migration هتشتغل تلقائيًا (prisma migrate deploy)
```

## الحالة
✅ مكتمل (محتاج النشر)
