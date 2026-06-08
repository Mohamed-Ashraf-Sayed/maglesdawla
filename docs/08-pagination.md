# المرحلة 8: Pagination

## الهدف
دعم pagination في الـ APIs وفي الموبايل لتحمل النمو.

## الباك إند

### 8.1 Contracts pagination
[backend/src/controllers/contracts.controller.js](../backend/src/controllers/contracts.controller.js)

`GET /api/contracts?page=1&limit=20`
يرجع `{ items, total, page, limit, hasMore }`.

### 8.2 Events pagination
[backend/src/controllers/events.controller.js](../backend/src/controllers/events.controller.js)

`GET /api/events?page=1&limit=50&upcoming=true`
نفس الشكل.

### 8.3 News & Members
كانوا متعملين قبل كده:
- `GET /api/news?page=1&limit=20`
- `GET /api/members?page=1&limit=20&q=&governorate=&judicialRank=`

## الموبايل

### 8.4 News List Controller
[mobile/lib/features/news/news_controller.dart](../mobile/lib/features/news/news_controller.dart)

`StateNotifier`-based pagination:
- `refresh()` - يجيب الصفحة الأولى
- `loadMore()` - يضيف الصفحة الجاية لما الـ scroll يقترب من النهاية

### 8.5 News Screen محدثة
[news_screen.dart](../mobile/lib/features/news/screens/news_screen.dart)
- `ScrollController` بيراقب الموقع
- `loadMore()` تلقائي قبل آخر 200px
- Loading indicator في آخر القائمة
- Empty state بـ pull-to-refresh
- Error state بـ retry button

### 8.6 Directory pagination
كانت موجودة فعلاً من البداية (المرحلة الأولى).

## ملاحظة
الـ Contracts و Events و Suggestions و Notifications ما زالت بـ FutureProvider بسيط.
هتبقى pageination تلقائي لما الـ APIs ترجع 20-50 item فقط في الـ default. لو احتاج النادي pagination حقيقي للـ contracts (تجاوز 100 تعاقد) نطبق نفس النمط.

## الحالة
✅ Backend pagination منشور
✅ News Mobile pagination مكتمل
