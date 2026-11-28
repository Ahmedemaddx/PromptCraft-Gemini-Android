# PromptCraft Gemini Mobile (Flutter — Android Flagship Edition)

**AI Image-to-Prompt & 1:1 Biometric Identity Fusion Studio** powered by Google Gemini — engineered by **Eng. Ahmed Emad (ByteAhmed)**.

---

## الميزات الرئيسية (Flagship Mobile Highlights)
- **تطابق 100% مع محرك نسخة ويندوز**: 5 منصات (`Gemini App`, `Midjourney v7`, `Flux`, `Imagen 4`, `SDXL`) × 4 أساليب وصف + منظّف عبارات الوجه الذكي + حد `1026` حرف + أزرار التحسين الأربعة مع **Undo**.
- **استوديو «ضع نفسك في الصورة»**: دمج صورتين بدقة بيومترية `MEDIA_RESOLUTION_HIGH` + حفظ **صورتك الافتراضية** محلياً لاستدعائها بضغطة واحدة + فتح تطبيق **Google Gemini** مباشرة.
- **قدرات أندرويد الحصرية**:
  - استقبال الصور مباشرة من قائمة المشاركة (**Android Share Sheet**) من أي تطبيق (صورة واحدة → استخراج برومبت، صورتان → استوديو دمج الهوية!).
  - قص ذكي مدمج (**Smart Region Cropper**)، كاميرا، لصق مباشر من حافظة أندرويد، وتحميل من روابط URL حتى 25MB.
  - خزنة مفاتيح مشفّرة عتادياً (**Android Keystore**) مع فحص متوازي وسرعة استجابة بالـ `ms` وتبديل تلقائي عند انتهاء الحصة.
  - سجل ومفضلة كامل بقاعدة بيانات **SQLite** مع بحث فوري وصور مصغّرة.
  - ثيم **Obsidian OLED Dark** + **Studio Daylight Light** + **Material You Dynamic Color** + لغة عربية RTL / إنجليزية LTR فورية.

---

## بناء التطبيق وتشغيله (Build Instructions)

### الخيار 1: البناء محلياً (Local Build)
تأكد من تثبيت **Flutter SDK (3.27+)** و**JDK 17** و**Android SDK** ثم نفّذ داخل مجلد `mobile`:

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

ستجد ملف الـ APK الخفيف لأغلب هواتف أندرويد الحديثة هنا:
`mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

### الخيار 2: البناء السحابي التلقائي عبر GitHub Actions
يحتوي المشروع على ملف جاهز في `.github/workflows/android-release.yml` (انسخه إلى جذر المستودع `.github/workflows/` إذا كان الـ repo على مستوى المجلد الأب). عند كل Push سيقوم GitHub ببناء وفحص ورفع ملفات **APK** و**AAB** جاهزة للتحميل مباشرة على هاتفك.

---

© 2026 ByteAhmed · Engineered by Eng. Ahmed Emad · https://byteahmed.wuaze.com/
