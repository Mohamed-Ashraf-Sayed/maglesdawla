# خطة الإصلاح الشاملة - Qodah ✅

كل المراحل العشرة خلصت. التطبيق دلوقتي جاهز من ناحية الأمان ومتطلبات الستور.

| # | المرحلة | الحالة | الملف |
|---|---|---|---|
| 1 | الباك إند: Async errors + UUID + حماية /uploads | ✅ منشور | [01-backend-security.md](01-backend-security.md) |
| 2 | Refresh tokens: rotation + revocation + race fix | ✅ منشور | [02-refresh-tokens.md](02-refresh-tokens.md) |
| 3 | نسيت كلمة المرور | ✅ منشور | [03-forgot-password.md](03-forgot-password.md) |
| 4 | التحقق من الإيميل | ✅ منشور | [04-email-verification.md](04-email-verification.md) |
| 5 | حذف الحساب | ✅ منشور | [05-account-deletion.md](05-account-deletion.md) |
| 6 | Privacy Policy + Terms | ✅ منشور | [06-privacy-terms.md](06-privacy-terms.md) |
| 7 | إصلاحات الموبايل | ✅ مكتمل | [07-mobile-fixes.md](07-mobile-fixes.md) |
| 8 | Pagination | ✅ مكتمل | [08-pagination.md](08-pagination.md) |
| 9 | Push Notifications | 🟡 scaffold (يحتاج Firebase config) | [09-push-notifications.md](09-push-notifications.md) |
| 10 | UX Polish + معمارية | ✅ Foundation | [10-polish.md](10-polish.md) |

## ✅ الجاهزية للنشر على ستور

| متطلب | الحالة |
|---|---|
| Privacy Policy URL | ✅ https://judges.etqanly.com/legal/privacy |
| Terms URL | ✅ https://judges.etqanly.com/legal/terms |
| نسيت كلمة المرور | ✅ في الأبلكيشن |
| حذف الحساب | ✅ في الأبلكيشن (Profile → حذف) |
| التحقق من الإيميل | ✅ تلقائي بعد التسجيل |
| HTTPS مع شهادة صالحة | ✅ Let's Encrypt |
| Encryption (ITSAppUsesNonExemptEncryption) | ✅ false في Info.plist |
| Permission descriptions | ✅ Photos, Camera في Info.plist |

## الباقي (يدوي قبل الستور)

- 🔵 إعداد حساب Apple Developer ($99/سنة) - أو حساب صاحب
- 🔵 إعداد Firebase للـ Push (إن أحببت) - مجاني
- 🔵 إعداد SMTP (sendgrid/SES) لإرسال الإيميلات الفعلية بدل الـ logs
- 🔵 مراجعة قانونية لـ Privacy/Terms
- 🔵 App Store Connect screenshots وأوصاف

## الرموز
- ✅ خلصت ومنشورة
- 🟡 قيد التنفيذ / منتظر إعداد خارجي
- 🔵 يدوي
- ⏳ منتظرة
