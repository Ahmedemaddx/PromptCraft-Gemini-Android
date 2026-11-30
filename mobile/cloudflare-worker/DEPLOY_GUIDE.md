# سيرفر Cloudflare Worker + D1 لبرنامج Prompt Gemini

تم نشر وتفعيل السيرفر السحابي الدائم لبرنامج **Prompt Gemini** بنجاح على حساب Cloudflare الخاص بك:

- **رابط الـ API المباشر:** `https://prompt-gemini-api.byteahmed.workers.dev`
- **لوحة التحكم والإحصائيات العربية:** `https://prompt-gemini-api.byteahmed.workers.dev/admin`
- **قاعدة البيانات (D1):** `prompt-gemini-db` (`52c1d7c2-b98e-42d8-8ebf-00432952b177`)
- **ملف الإعدادات:** `wrangler.jsonc`

## ما يقدّمه السيرفر تلقائياً
- يخفي مفاتيح Google Gemini الـ 3 بالكامل داخل **Cloudflare Secrets** (`GEMINI_API_KEYS`) ولا تظهر أبداً داخل الـ APK أو GitHub.
- يبدّل بين المفاتيح تلقائياً وبصمت عند انتهاء حصة أي مفتاح مع توزيع عشوائي متوازن للحمل.
- يضبط الحصة اليومية المجانية (**4 صور/يوم** بتوقيت المحيط الهادئ) ويدعم تعديلها عن بُعد من `/admin` فوراً.
- يجمع إحصائيات مجهولة وخفيفة: إجمالي المستخدمين، النشطون يومياً/أسبوعياً/شهرياً (DAU/WAU/MAU)، **الدول**، موديلات الهواتف، وإصدارات التطبيق.
- يغذي نظام **التحديث المباشر داخل التطبيق** تلقائياً من GitHub Releases (`Ahmedemaddx/PromptCraft-Gemini-Android`).

---

## كيف تعدّل المفاتيح أو كلمة مرور الإدارة لاحقاً؟ (بدون إعادة بناء التطبيق!)

من لوحة تحكم **Cloudflare Dashboard**:
1. افتح **Workers & Pages** → اختر **`prompt-gemini-api`**.
2. اذهب إلى **Settings** → **Variables and Secrets**.
3. عدّل أياً من السرّين التاليين:
   - **`GEMINI_API_KEYS`**: أضف أو بدّل مفاتيح Gemini مفصولة بفاصلة `AQ.key1,AQ.key2,AQ.key3` (يمكنك إضافة مفتاح رابع وخامس في أي وقت).
   - **`ADMIN_PASSWORD`**: لتغيير كلمة مرور لوحة الإحصائيات `/admin` متى شئت.

---

## إعادة النشر يدوياً من جهازك عند تعديل الكود مستقبلاً (اختياري)

```powershell
# داخل مجلد mobile/cloudflare-worker
npx wrangler login
npx wrangler deploy
```

> ملاحظة أمنية: لا تضع أبداً مفاتيح `GEMINI_API_KEYS` أو `ADMIN_PASSWORD` داخل ملف `wrangler.jsonc` أو GitHub — احتفظ بها دائماً في **Cloudflare Secrets** فقط.
