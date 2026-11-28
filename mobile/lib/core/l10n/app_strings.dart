/// Complete Arabic (RTL) & English (LTR) localization system for PromptCraft Gemini Mobile.
library;

import 'package:flutter/material.dart';

class AppStrings {
  const AppStrings(this.lang);

  final String lang;

  bool get isRtl => lang == 'ar';
  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  /// Smart BiDi detector: determines whether a generated prompt is primarily Arabic.
  static bool isTextPrimarilyArabic(String text) {
    final arabicMatches = RegExp(r'[\u0600-\u06FF]').allMatches(text).length;
    final latinMatches = RegExp(r'[A-Za-z]').allMatches(text).length;
    return arabicMatches > latinMatches;
  }

  String t(String key, [Map<String, Object?> params = const {}]) {
    final table = _translations[lang] ?? _translations['ar']!;
    var val = table[key] ?? _translations['en']![key] ?? key;
    if (params.isNotEmpty) {
      params.forEach((k, v) {
        val = val.replaceAll('{$k}', '${v ?? ''}');
      });
    }
    return val;
  }

  String formatNumber(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final revIdx = s.length - i;
      buf.write(s[i]);
      if (revIdx > 1 && revIdx % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }
}

const Map<String, Map<String, String>> _translations =
    <String, Map<String, String>>{
  'ar': <String, String>{
    // Navigation Tabs
    'nav_extract': 'استخراج',
    'nav_identity': 'ضع نفسك',
    'nav_history': 'السجل',
    'nav_settings': 'الإعدادات',

    // Onboarding
    'onboard_badge': 'استوديو الذكاء الاصطناعي للموبايل',
    'onboard_title': 'أهلاً بك في\nPromptCraft Gemini',
    'onboard_sub':
        'حوّل أي صورة إلى برومبت احترافي جاهز، أو ضع نفسك داخل أي صورة بملامحك الحقيقية 100% — مجاناً وبخصوصية تامة عبر مفتاح Google Gemini الخاص بك.',
    'onboard_step1': '١. احصل على مفتاح مجاني من Google AI Studio',
    'onboard_step2': '٢. الصق المفتاح هنا ليُحفظ مشفّراً على جهازك فقط',
    'onboard_get_key': 'احصل على مفتاح مجاني ↗',
    'onboard_test_start': 'فحص والبدء الآن',
    'onboard_skip': 'الدخول للتطبيق أولاً',
    'onboard_key_ok': 'المفتاح يعمل بامتياز ({ms}ms) — جاري الدخول…',
    'onboard_key_bad': 'المفتاح غير صالح أو تعذّر التحقق منه',

    // Tab 1: Extract Studio
    'tab_extract_title': 'استخراج برومبت',
    'source_image': 'الصورة الأصلية',
    'drop_title': 'أضف صورة لتحليلها بالذكاء الاصطناعي',
    'drop_sub': 'اختر من المعرض أو التقط بالكاميرا أو الصق أو شارك من أي تطبيق',
    'btn_gallery': 'المعرض',
    'btn_camera': 'الكاميرا',
    'btn_paste': 'لصق',
    'btn_url': 'رابط',
    'btn_crop': 'قص',
    'btn_replace': 'تغيير',
    'btn_clear': 'مسح',
    'url_dialog_title': 'تحميل صورة من رابط',
    'url_dialog_hint': 'https://example.com/photo.jpg',
    'url_download': 'تحميل',
    'downloading_url': 'جاري تحميل الصورة من الرابط…',
    'download_failed': 'تعذّر تحميل الصورة من الرابط:\n{err}',
    'load_failed': 'تعذّر فتح الصورة:\n{err}',
    'status_pasted': 'تم لصق الصورة بنجاح!',
    'status_no_clip_img': 'لا توجد صورة أو رابط صورة في الحافظة حالياً.',
    'status_shared_received': 'تم استلام الصورة من المشاركة — جاهز للتوليد!',
    'status_shared_fusion': 'تم استلام الصورتين في استوديو دمج الهوية!',

    // Platforms
    'platform_label': 'المنصة المستهدفة',
    'plat_gemini_app': 'Gemini App',
    'plat_gemini_app_sub': 'صياغة طبيعية متماسكة مخصصة لتطبيق Gemini (الموصى به)',
    'plat_midjourney': 'Midjourney v7',
    'plat_midjourney_sub': 'وصف بصري مركّز مع إضافة --ar و --v 7 تلقائياً',
    'plat_flux': 'Flux Pro / Dev',
    'plat_flux_sub': 'وصف واقعي دقيق للخامات والإضاءة والنصوص الظاهرة',
    'plat_imagen': 'Imagen 4',
    'plat_imagen_sub': 'موجز تصوير استوديو منظم وواضح',
    'plat_sdxl': 'SDXL / عام',
    'plat_sdxl_sub': 'وصف مفصّل بصيغة مناسبة لنماذج الانتشار العامة',

    // Modes
    'mode_label': 'أسلوب الوصف',
    'mode_sheet_title': 'اختر أسلوب التحليل والوصف',
    'mode_exact_replica': 'نسخة طبق الأصل (1:1)',
    'mode_exact_replica_desc':
        'وصف شامل لكل تفاصيل الصورة شاملة الوجه والشعر والملامح والإضاءة والمشهد.',
    'mode_identity_lock': 'تثبيت الهوية لـ Gemini (بصورتك)',
    'mode_identity_lock_desc':
        'الأنسب عند إرفاق صورتك الشخصية في تطبيق Gemini؛ يثبّت الوضعية والملابس دون وصف الوجه أو الشعر.',
    'mode_compact_pose': 'مختصر لتثبيت الوضعية (≤1026)',
    'mode_compact_pose_desc':
        'برومبت مضغوط ومباشر أقل من 1026 حرفاً بدون وصف الوجه أو الشعر.',
    'mode_forensic_detailed': 'تحليل فني وتقني دقيق',
    'mode_forensic_detailed_desc':
        'وصف هندسي للكاميرا والعدسة والإضاءة والخامات بدون وصف الوجه.',

    // Custom Edits & Quick Suggestions
    'custom_edit_label': 'تعديلات إضافية (اختياري — عربي أو إنجليزي)',
    'custom_edit_hint':
        'مثال: بدّل الملابس لبدلة سوداء رسمية، خلفية وقت الغروب، إضاءة سينمائية…',
    'chip_cinematic': 'إضاءة سينمائية',
    'chip_sunset': 'إضاءة غروب دافئة',
    'chip_suit': 'بدلة رسمية سوداء',
    'chip_studio': 'خلفية استوديو فاخرة',

    // Generation & Result
    'generate': 'توليد البرومبت',
    'cancel': 'إيقاف التوليد',
    'analyzing_step': 'جاري التحليل عبر {model}…',
    'optimizing_step': 'جاري تجهيز الصورة بأعلى جودة…',
    'generated_prompt': 'البرومبت الناتج',
    'prompt_placeholder': 'سيظهر البرومبت الاحترافي الجاهز للنسخ هنا…',
    'copy': 'نسخ',
    'copied': 'تم النسخ!',
    'share': 'مشاركة',
    'save_txt': 'ملف .txt',
    'open_gemini': 'فتح Gemini',
    'fullscreen_read': 'قراءة كاملة',
    'undo': 'تراجع',
    'refine_expand': 'تفصيل أكثر',
    'refine_shorten': 'اختصار',
    'refine_gemini': 'تحسين لـ Gemini',
    'refine_ar': 'ترجمة للعربية',
    'refine_working': 'جاري تحسين البرومبت…',
    'refine_done': 'تم تحسين البرومبت بنجاح!',
    'status_prompt_ready': 'البرومبت جاهز — {chars} حرف · {words} كلمة',
    'status_prompt_ready_copied':
        'البرومبت جاهز وتم نسخه تلقائياً — {chars} حرف · {words} كلمة',
    'status_copied': 'تم نسخ البرومبت إلى الحافظة.',
    'status_cancelled': 'تم إيقاف التوليد.',
    'status_cleared': 'تم مسح الصورة والبرومبت.',
    'status_model_fallback':
        'النموذج «{old}» غير متاح — تم التبديل تلقائياً إلى «{new}».',
    'status_key_rotated':
        'المفتاح #{skipped} ({reason}) — جاري الانتقال للمفتاح #{new}…',
    'chars_unit': 'حرف',
    'words_unit': 'كلمة',

    // Tab 2: Identity Studio
    'id_title': 'ضع نفسك في الصورة',
    'id_sub':
        'ارفع صورتك الشخصية + الصورة المطلوبة لتحصل على برومبت دمج جراحي يثبّت ملامحك الحقيقية 100% في تطبيق Gemini.',
    'id_user_card': '1. صورتك الشخصية',
    'id_user_tag': 'الهوية',
    'id_user_drop': 'صورتك الواضحة\nللـوجه والشعر',
    'id_target_card': '2. الصورة المطلوبة',
    'id_target_tag': 'المشهد',
    'id_target_drop': 'الوضعية والملابس\nوالخلفية والإضاءة',
    'id_use_saved_portrait': 'صورتي المحفوظة',
    'id_save_portrait': 'حفظ كصورتي الافتراضية',
    'id_portrait_saved': 'تم حفظ صورتك الشخصية الافتراضية على الجهاز!',
    'id_portrait_deleted': 'تم حذف الصورة الافتراضية.',
    'id_swap_slots': 'تبديل الصورتين',
    'id_transfer_label': 'نطاق الدمج والنقل',
    'id_transfer_full': 'تطابق كامل (المشهد والملابس)',
    'id_transfer_keep_outfit': 'نفس المشهد بملابسي',
    'id_extra_hint':
        'تعديل إضافي اختياري (مثال: احتفظ بالنظارة، إضاءة غروب دافئة…)',
    'id_run_btn': 'توليد برومبت الدمج لتطبيق Gemini',
    'id_analyzing': 'تحليل بيومتري للصورتين عبر {model}…',
    'id_result_title': 'برومبت الدمج الجاهز لتطبيق Gemini',
    'id_audit_title': 'تدقيق تثبيت الهوية',
    'id_steps_title': 'طريقة الاستخدام في تطبيق Gemini:',
    'id_step_1': 'انسخ البرومبت (تم النسخ تلقائياً)',
    'id_step_2': 'افتح محادثة جديدة (New Chat) في تطبيق Gemini',
    'id_step_3': 'ارفع صورتك أولاً ثم الصورة المطلوبة ثانياً والصق البرومبت',
    'id_need_both': 'يرجى اختيار صورتك الشخصية (1) والصورة المطلوبة (2) أولاً.',
    'id_done_copied': 'تم تجهيز برومبت الدمج ونسخه تلقائياً عبر {model}!',
    'id_done_prompt': 'تم تجهيز برومبت الدمج بنجاح عبر {model}!',

    // Tab 3: History
    'history_title': 'السجل والمفضلة',
    'history_search': 'ابحث داخل البرومبتات أو المنصة…',
    'history_all': 'الكل',
    'history_fav_only': 'المفضلة',
    'history_extract_tag': 'استخراج',
    'history_fusion_tag': 'دمج هوية',
    'history_clear': 'مسح السجل',
    'history_clear_title': 'تأكيد مسح السجل',
    'history_clear_msg': 'هل تريد حذف جميع البرومبتات غير المفضلة أم مسح الكل؟',
    'history_clear_keep_fav': 'إبقاء المفضلة',
    'history_clear_all': 'حذف الكل',
    'history_empty': 'لا توجد برومبتات محفوظة بعد',
    'history_empty_sub': 'ستُحفظ جميع البرومبتات التي تولّدها هنا تلقائياً مع صورها المصغرة.',
    'history_no_match': 'لا توجد نتائج مطابقة للبحث.',
    'history_restored': 'تم استرجاع البرومبت ونسخه إلى الحافظة!',
    'history_deleted': 'تم حذف العنصر من السجل',
    'just_now': 'الآن',
    'mins_ago': 'منذ {n} د',
    'hours_ago': 'منذ {n} س',
    'days_ago': 'منذ {n} يوم',

    // Tab 4: Settings & Vault
    'settings_title': 'الإعدادات وخزنة المفاتيح',
    'settings_keys_sec': 'مفاتيح Google Gemini API (تبديل تلقائي)',
    'settings_keys_sub': 'مشفّرة محلياً عبر Android Keystore — لا تغادر جهازك أبداً',
    'settings_test_all': 'فحص الكل',
    'settings_paste_bulk': 'لصق متعدد',
    'settings_remove_invalid': 'حذف غير الصالح',
    'settings_add_key': 'إضافة مفتاح جديد',
    'settings_key_placeholder': 'الصق مفتاح Gemini API (AIza… أو AQ.…)',
    'settings_bulk_title': 'إضافة عدة مفاتيح دفعة واحدة',
    'settings_bulk_hint': 'الصق كل مفتاح في سطر مستقل (تُزال المكررات تلقائياً)',
    'settings_add': 'إضافة',
    'settings_summary_total': 'الإجمالي',
    'settings_summary_ok': 'يعمل',
    'settings_summary_quota': 'الحصة',
    'settings_summary_bad': 'غير صالح',
    'settings_badge_working': 'يعمل ({ms}ms)',
    'settings_badge_quota': 'انتهت الحصة',
    'settings_badge_invalid': 'غير صالح',
    'settings_badge_testing': 'جاري الفحص…',
    'settings_badge_untested': 'غير مفحوص',
    'settings_no_invalid': 'لا توجد مفاتيح غير صالحة حالياً. اضغط «فحص الكل» أولاً.',
    'settings_model_sec': 'النماذج المجانية المُختبَرة',
    'settings_fetch_models': 'تحديث القائمة',
    'settings_fetching': 'جاري التحديث…',
    'settings_models_updated': 'تم تحديث {n} نموذج مجاني!',
    'settings_appearance_sec': 'المظهر واللغة والتفضيلات',
    'settings_lang_label': 'لغة الواجهة',
    'settings_theme_label': 'مظهر التطبيق',
    'theme_dark': 'داكن OLED',
    'theme_light': 'فاتح',
    'theme_system': 'النظام',
    'settings_dynamic_color': 'ألوان Material You (من خلفية الهاتف)',
    'settings_auto_copy': 'نسخ البرومبت تلقائياً فور التوليد',
    'settings_haptics': 'الاهتزاز اللمسي التفاعلي (Haptics)',
    'status_keys_pill': '{working}/{total}',

    // About ByteAhmed
    'about_sec': 'عن البرنامج والمطوّر',
    'about_sub':
        'استوديو تحويل الصور إلى برومبت احترافي ودمج الهوية بالذكاء الاصطناعي عبر Google Gemini',
    'about_guide_title': 'دليل الاستخدام السريع',
    'about_step1_t': '١. أضف مفتاح Gemini المجاني',
    'about_step1_d':
        'احصل على مفتاح مجاني من Google AI Studio وأضفه في خزنة المفاتيح، ويمكنك إضافة أكثر من مفتاح للتبديل التلقائي.',
    'about_step2_t': '٢. استخرج برومبت من أي صورة',
    'about_step2_d':
        'اختر صورة أو شاركها من أي تطبيق إلى PromptCraft، حدد المنصة والأسلوب واضغط توليد ليُنسخ فوراً.',
    'about_step3_t': '٣. ضع نفسك في أي صورة بدقة 100%',
    'about_step3_d':
        'ارفع صورتك الواضحة + الصورة المطلوبة، انسخ برومبت الدمج وافتح محادثة جديدة في تطبيق Gemini وارفع الصورتين بنفس الترتيب.',
    'about_dev_name': 'م. أحمد عماد — ByteAhmed',
    'about_dev_role': 'مهندس برمجيات ومؤسس استوديو ByteAhmed  ·  أسيوط، مصر',
    'about_dev_bio':
        'متخصص في هندسة وتطوير تطبيقات سريعة وعملية تحترم الخصوصية وأدوات الذكاء الاصطناعي الاحترافية بواجهات عصرية تدعم العربية والإنجليزية.',
    'about_updates_note':
        'جميع التحديثات والإصدارات الجديدة للبرنامج تُنشر حصرياً عبر الموقع الرسمي لـ ByteAhmed.',
    'about_btn_website': 'الموقع الرسمي',
    'about_btn_facebook': 'فيسبوك',
    'about_btn_whatsapp': 'واتساب للدعم',
    'about_btn_telegram': 'تليجرام للدعم',
    'about_copyright': '© 2026 ByteAhmed · م. أحمد عماد',

    // Common & Errors
    'err_img_required': 'يرجى اختيار أو لصق صورة أولاً.',
    'err_key_missing': 'يرجى إضافة مفتاح Google Gemini API واحد على الأقل من الإعدادات.',
    'err_api_title': 'تعذّر التوليد',
    'err_no_prompt': 'لا يوجد برومبت متاح حالياً.',
    'go_settings': 'فتح الإعدادات',
    'close': 'إغلاق',
    'confirm_cancel': 'إلغاء',
  },
  'en': <String, String>{
    // Navigation Tabs
    'nav_extract': 'Extract',
    'nav_identity': 'Identity',
    'nav_history': 'History',
    'nav_settings': 'Settings',

    // Onboarding
    'onboard_badge': 'Mobile AI Prompt Studio',
    'onboard_title': 'Welcome to\nPromptCraft Gemini',
    'onboard_sub':
        'Turn any image into a precision AI prompt, or place yourself into any photo with 100% biometric accuracy — free & privacy-first using your own Google Gemini key.',
    'onboard_step1': '1. Get a free API key from Google AI Studio',
    'onboard_step2': '2. Paste it below — encrypted locally on your phone',
    'onboard_get_key': 'Get Free API Key ↗',
    'onboard_test_start': 'Verify & Launch Studio',
    'onboard_skip': 'Explore App First',
    'onboard_key_ok': 'Key verified ({ms}ms) — launching studio…',
    'onboard_key_bad': 'Invalid key or verification failed',

    // Tab 1: Extract Studio
    'tab_extract_title': 'Extract Prompt',
    'source_image': 'Source Image',
    'drop_title': 'Add an image to reverse-engineer',
    'drop_sub': 'Pick from Gallery, snap via Camera, paste, or share from any app',
    'btn_gallery': 'Gallery',
    'btn_camera': 'Camera',
    'btn_paste': 'Paste',
    'btn_url': 'URL',
    'btn_crop': 'Crop',
    'btn_replace': 'Replace',
    'btn_clear': 'Clear',
    'url_dialog_title': 'Fetch Image from URL',
    'url_dialog_hint': 'https://example.com/photo.jpg',
    'url_download': 'Download',
    'downloading_url': 'Downloading image from URL…',
    'download_failed': 'Failed to fetch image from URL:\n{err}',
    'load_failed': 'Could not load image:\n{err}',
    'status_pasted': 'Image pasted successfully!',
    'status_no_clip_img': 'No image or image URL found in clipboard.',
    'status_shared_received': 'Shared image received — ready to generate!',
    'status_shared_fusion': 'Both shared photos loaded into Identity Studio!',

    // Platforms
    'platform_label': 'Target Platform',
    'plat_gemini_app': 'Gemini App',
    'plat_gemini_app_sub': 'Natural photographic prose tailored for Gemini App (Recommended)',
    'plat_midjourney': 'Midjourney v7',
    'plat_midjourney_sub': 'High-signal visual phrases with auto --ar & --v 7 flags',
    'plat_flux': 'Flux Pro / Dev',
    'plat_flux_sub': 'Tactile materials, spatial depth & verbatim quoted text',
    'plat_imagen': 'Imagen 4',
    'plat_imagen_sub': 'Structured photographic studio brief',
    'plat_sdxl': 'SDXL / General',
    'plat_sdxl_sub': 'Dense descriptive tags for general diffusion models',

    // Modes
    'mode_label': 'Prompt Mode',
    'mode_sheet_title': 'Select Analysis & Prompt Mode',
    'mode_exact_replica': 'Exact Replica (1:1)',
    'mode_exact_replica_desc':
        'Full visual clone including face, hair, expression, wardrobe, lighting & scene.',
    'mode_identity_lock': 'Gemini Identity-Lock (My Face)',
    'mode_identity_lock_desc':
        'Best when attaching your own face photo in Gemini App — locks pose, outfit & lighting without describing face or hair.',
    'mode_compact_pose': 'Compact Pose-Lock (≤1026)',
    'mode_compact_pose_desc':
        'Token-efficient prompt under 1,026 chars without facial/hair descriptions.',
    'mode_forensic_detailed': 'Forensic Technical Breakdown',
    'mode_forensic_detailed_desc':
        'Technical camera, optics, lighting & material spec without face/hair details.',

    // Custom Edits & Quick Suggestions
    'custom_edit_label': 'Extra Modifications (Optional — Arabic or English)',
    'custom_edit_hint':
        'e.g. Change outfit to black suit, sunset beach background, cinematic lighting…',
    'chip_cinematic': 'Cinematic lighting',
    'chip_sunset': 'Warm golden sunset',
    'chip_suit': 'Formal black suit',
    'chip_studio': 'Luxury studio backdrop',

    // Generation & Result
    'generate': 'Generate Prompt',
    'cancel': 'Stop',
    'analyzing_step': 'Analyzing via {model}…',
    'optimizing_step': 'Optimizing image resolution…',
    'generated_prompt': 'Generated Prompt',
    'prompt_placeholder': 'Your precision ready-to-paste prompt will appear here…',
    'copy': 'Copy',
    'copied': 'Copied!',
    'share': 'Share',
    'save_txt': 'Export .txt',
    'open_gemini': 'Open Gemini',
    'fullscreen_read': 'Full View',
    'undo': 'Undo',
    'refine_expand': 'More Detail',
    'refine_shorten': 'Shorter',
    'refine_gemini': 'Optimize Gemini',
    'refine_ar': 'Arabic',
    'refine_working': 'Refining prompt…',
    'refine_done': 'Prompt refined successfully!',
    'status_prompt_ready': 'Prompt ready — {chars} chars · {words} words',
    'status_prompt_ready_copied':
        'Prompt ready & auto-copied — {chars} chars · {words} words',
    'status_copied': 'Prompt copied to clipboard.',
    'status_cancelled': 'Generation cancelled.',
    'status_cleared': 'Cleared image and prompt.',
    'status_model_fallback':
        'Model "{old}" unavailable — switched to "{new}".',
    'status_key_rotated':
        'Key #{skipped} ({reason}) — switching to Key #{new}…',
    'chars_unit': 'chars',
    'words_unit': 'words',

    // Tab 2: Identity Studio
    'id_title': 'Put Yourself in Any Photo',
    'id_sub':
        'Upload your clear face photo + target scene photo to generate a surgical 2-photo fusion prompt for Google Gemini App.',
    'id_user_card': '1. Your Photo',
    'id_user_tag': 'Identity',
    'id_user_drop': 'Clear face &\nhair portrait',
    'id_target_card': '2. Target Photo',
    'id_target_tag': 'Scene',
    'id_target_drop': 'Pose, outfit &\nbackground scene',
    'id_use_saved_portrait': 'My Saved Portrait',
    'id_save_portrait': 'Save as Default Portrait',
    'id_portrait_saved': 'Default personal portrait saved locally!',
    'id_portrait_deleted': 'Saved portrait removed.',
    'id_swap_slots': 'Swap Photos',
    'id_transfer_label': 'Transfer Scope',
    'id_transfer_full': 'Full Match (Scene & Outfit)',
    'id_transfer_keep_outfit': 'Keep My Outfit',
    'id_extra_hint':
        'Optional tweak (e.g. keep sunglasses, warm sunset light, black jacket…)',
    'id_run_btn': 'Generate 2-Photo Prompt for Gemini',
    'id_analyzing': 'Forensic dual-photo analysis via {model}…',
    'id_result_title': 'Ready-to-Use 2-Photo Gemini Prompt',
    'id_audit_title': 'Identity Lock Audit',
    'id_steps_title': 'How to apply inside Google Gemini App:',
    'id_step_1': 'Copy the generated prompt (auto-copied)',
    'id_step_2': 'Start a New Chat in Google Gemini App',
    'id_step_3': 'Attach Your Photo 1st, Target Photo 2nd, then paste!',
    'id_need_both': 'Please upload BOTH your photo (1) and target photo (2) first.',
    'id_done_copied': '2-Photo fusion prompt ready & auto-copied via {model}!',
    'id_done_prompt': '2-Photo fusion prompt ready via {model}!',

    // Tab 3: History
    'history_title': 'History & Favorites',
    'history_search': 'Search prompts, platforms, or models…',
    'history_all': 'All',
    'history_fav_only': 'Favorites',
    'history_extract_tag': 'Extract',
    'history_fusion_tag': 'Identity Fusion',
    'history_clear': 'Clear',
    'history_clear_title': 'Clear History',
    'history_clear_msg': 'Delete non-favorite items or clear everything?',
    'history_clear_keep_fav': 'Keep Favorites',
    'history_clear_all': 'Delete All',
    'history_empty': 'No saved prompts yet',
    'history_empty_sub':
        'Every prompt you generate is automatically saved here with its preview thumbnail.',
    'history_no_match': 'No matching prompts found.',
    'history_restored': 'Prompt restored & copied to clipboard!',
    'history_deleted': 'Removed from history',
    'just_now': 'Just now',
    'mins_ago': '{n}m ago',
    'hours_ago': '{n}h ago',
    'days_ago': '{n}d ago',

    // Tab 4: Settings & Vault
    'settings_title': 'Settings & API Vault',
    'settings_keys_sec': 'Google Gemini API Keys (Auto-Failover Pool)',
    'settings_keys_sub': 'Encrypted locally via Android Keystore — never leaves your device',
    'settings_test_all': 'Test All',
    'settings_paste_bulk': 'Bulk Paste',
    'settings_remove_invalid': 'Remove Invalid',
    'settings_add_key': 'Add API Key',
    'settings_key_placeholder': 'Paste Gemini API key (AIza… or AQ.…)',
    'settings_bulk_title': 'Paste Multiple API Keys',
    'settings_bulk_hint': 'Paste one key per line (duplicates removed automatically)',
    'settings_add': 'Add',
    'settings_summary_total': 'Total',
    'settings_summary_ok': 'Active',
    'settings_summary_quota': 'Quota',
    'settings_summary_bad': 'Invalid',
    'settings_badge_working': 'Active ({ms}ms)',
    'settings_badge_quota': 'Quota',
    'settings_badge_invalid': 'Invalid',
    'settings_badge_testing': 'Testing…',
    'settings_badge_untested': 'Untested',
    'settings_no_invalid': 'No keys are currently marked Invalid. Run "Test All" first.',
    'settings_model_sec': 'Verified Free-Tier Gemini Models',
    'settings_fetch_models': 'Fetch Live',
    'settings_fetching': 'Fetching…',
    'settings_models_updated': 'Updated {n} free-tier models!',
    'settings_appearance_sec': 'Appearance, Language & Behavior',
    'settings_lang_label': 'Interface Language',
    'settings_theme_label': 'App Theme',
    'theme_dark': 'OLED Dark',
    'theme_light': 'Light',
    'theme_system': 'System',
    'settings_dynamic_color': 'Material You Dynamic Color',
    'settings_auto_copy': 'Auto-copy generated prompt to clipboard',
    'settings_haptics': 'Tactile Haptic Feedback',
    'status_keys_pill': '{working}/{total}',

    // About ByteAhmed
    'about_sec': 'About & Developer',
    'about_sub':
        'AI Image-to-Prompt & 1:1 Biometric Identity Fusion Studio powered by Google Gemini',
    'about_guide_title': 'Quick Start Guide',
    'about_step1_t': '1. Add Your Free Gemini API Key',
    'about_step1_d':
        'Grab a free key from Google AI Studio and save one or more keys for seamless automatic failover.',
    'about_step2_t': '2. Extract Prompt from Any Image',
    'about_step2_d':
        'Pick, capture, paste, or share an image from any app into PromptCraft, choose your platform & mode, and generate.',
    'about_step3_t': '3. Put Yourself in Any Photo (100% Accuracy)',
    'about_step3_d':
        'Upload your clear portrait + target scene photo, copy the fusion prompt, open a New Chat in Gemini App, attach both photos in order, and paste.',
    'about_dev_name': 'Eng. Ahmed Emad — ByteAhmed',
    'about_dev_role': 'Software Engineer & Founder of ByteAhmed  ·  Assiut, Egypt',
    'about_dev_bio':
        'Building fast, privacy-first software and practical AI tools from scratch with clean architecture and polished bilingual interfaces.',
    'about_updates_note':
        'All official releases and updates are published exclusively on the ByteAhmed website.',
    'about_btn_website': 'Website',
    'about_btn_facebook': 'Facebook',
    'about_btn_whatsapp': 'WhatsApp',
    'about_btn_telegram': 'Telegram',
    'about_copyright': '© 2026 ByteAhmed · Eng. Ahmed Emad',

    // Common & Errors
    'err_img_required': 'Please pick, paste, or share an image first.',
    'err_key_missing': 'Please add at least one Google Gemini API key in Settings.',
    'err_api_title': 'Generation Error',
    'err_no_prompt': 'No prompt available.',
    'go_settings': 'Open Settings',
    'close': 'Close',
    'confirm_cancel': 'Cancel',
  },
};
