/// Complete Arabic (RTL) & English (LTR) localization system for Prompt Gemini.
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

  String t(String key, [Map<String, Object?> params = const <String, Object?>{}]) {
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
    'onboard_badge': 'استوديو برومبتات Gemini للموبايل',
    'onboard_title': 'أهلاً بك في\nPrompt Gemini',
    'onboard_sub':
        'حوّل أي صورة إلى برومبت احترافي جاهز لتطبيق Gemini، أو ضع نفسك داخل أي صورة بملامحك الحقيقية 100% — بخفة وسلاسة على جميع الهواتف.',
    'onboard_feat_quota': '4 صور مجانية كل يوم مباشرة بدون إعداد مسبق',
    'onboard_feat_compress': 'ضغط تلقائي للصور ≤ 400KB لسرعة فائقة وتوفير التوكن',
    'onboard_feat_gemini': 'فتح Gemini وإدراج البرومبت تلقائياً بضغطة زر',
    'onboard_start_free': 'ابدأ مجاناً الآن (4 صور يومياً)',
    'onboard_add_own_key_toggle': 'أو أضف مفتاحك الخاص (استخدام مفتوح)',
    'onboard_how_to_get_key': 'كيف أحصل على مفتاح مجاني؟ (شرح بالخطوات)',
    'onboard_step1': '١. احصل على مفتاح مجاني من Google AI Studio',
    'onboard_step2': '٢. الصق المفتاح هنا ليُحفظ مشفّراً على جهازك فقط',
    'onboard_get_key': 'احصل على مفتاح مجاني ↗',
    'onboard_test_start': 'فحص المفتاح والبدء الآن',
    'onboard_skip': 'الدخول بالحصة المجانية (4 صور/يوم)',
    'onboard_key_ok': 'المفتاح يعمل بامتياز ({ms}ms) — جاري الدخول…',
    'onboard_key_bad': 'المفتاح غير صالح أو تعذّر التحقق منه',

    // Daily Quota & Key Mode
    'quota_pill_free': '{rem}/{total}',
    'quota_pill_personal': 'مفتاحك',
    'quota_sheet_title': 'الحصة اليومية ومصدر المفاتيح',
    'quota_mode_free_title': 'الحصة المجانية للبرنامج',
    'quota_mode_free_desc': 'متبقي لك {rem} من {total} صور اليوم من مفاتيح البرنامج',
    'quota_mode_personal_title': 'مفتاحك الخاص مفعّل',
    'quota_mode_personal_desc':
        'تستخدم مفتاح Google Gemini الخاص بك (بدون حد الـ 4 صور اليومي للبرنامج)',
    'quota_reset_line':
        'تتجدد الحصة يومياً الساعة {time} بتوقيتك المحلي (بعد {remaining})',
    'quota_reset_pacific_note':
        'يُصفَّر العداد يومياً الساعة 12:00 منتصف الليل بتوقيت المحيط الهادئ ويُحسب تلقائياً حسب بلدك',
    'quota_upgrade_title': 'استخدم مفتاحك المجاني الخاص بلا قيود!',
    'quota_upgrade_desc':
        'يمكنك إنشاء مفتاح Google AI Studio مجاني تماماً بدون بطاقة بنكية واستخدامه مباشرة لتجاوز حد 4 صور يومياً وتجنب ضغط الطلبات.',
    'quota_btn_add_own_key': 'إضافة مفتاحي الخاص الآن',
    'quota_btn_guide': 'شرح كيفية الحصول على مفتاح مجاني',
    'quota_switch_personal': 'تفعيل مفاتيحي الخاصة (تجاوز حد 4 صور/يوم)',

    // Smart API Error Recognition & Own-Key Suggestion Sheet
    'suggest_limit_title': 'انتهت حصتك المجانية اليوم (4/4)',
    'suggest_limit_body':
        'لقد استهلكت الـ 4 صور المجانية المتاحة اليوم من حصة البرنامج. أضف مفتاح Gemini المجاني الخاص بك للمتابعة فوراً بدون انتظار!',
    'suggest_rate_title': 'ضغط طلبات مرتفع (Too Many Requests)',
    'suggest_rate_body':
        'وصل عدد الطلبات على الـ API للحد المسموح حالياً (خطأ 429). نقترح استخدام مفتاح Google Gemini المجاني الخاص بك للحصول على استجابة فورية ومستقرة.',
    'suggest_daily_title': 'انتهت الحصة اليومية لـ API',
    'suggest_daily_body':
        'تم الوصول للحد اليومي للطلبات على المفاتيح الحالية. يمكنك إضافة مفتاح خاص مجاني من Google AI Studio والاستمرار فوراً!',
    'suggest_busy_title': 'الخدمة مشغولة مؤقتاً',
    'suggest_busy_body':
        'تعذّر إكمال الطلب عبر مفاتيح البرنامج حالياً. أضف مفتاحك الخاص المجاني للعمل بشكل مباشر وسريع.',
    'err_network': 'تعذّر الاتصال بالإنترنت — تأكد من الشبكة وحاول مرة أخرى.',
    'err_network_prefix': 'تعذّر الاتصال بالسيرفر',
    'err_network_cloud':
        'تعذّر الاتصال بالسيرفر ({reason}) — تأكد من الإنترنت وضبط التاريخ أو أضف مفتاحك الخاص من الإعدادات.',
    'err_server': 'خوادم Google Gemini مشغولة مؤقتاً — يرجى المحاولة بعد لحظات.',
    'err_safety':
        'عادت الاستجابة فارغة أو تم حجبها من فلاتر الأمان — جرّب صورة أخرى أو تعديلاً مختلفاً.',
    'err_personal_key_invalid':
        'مفتاحك الخاص غير صالح أو منتهي — يرجى فحصه أو تغييره من الإعدادات.',

    // Step-by-step How-to-Get-Own-Key Guide
    'guide_title': 'كيف تحصل على مفتاح Gemini مجاني؟',
    'guide_sub':
        'الطريقة الرسمية من جوجل — مجانية 100% ولا تحتاج لبطاقة بنكية وتستغرق أقل من دقيقة:',
    'guide_s1_t': '١. افتح موقع Google AI Studio',
    'guide_s1_d':
        'اضغط زر «افتح Google AI Studio» بالأسفل وسجّل الدخول بحساب جوجل (Gmail) العادي.',
    'guide_s2_t': '٢. اضغط Create API key',
    'guide_s2_d':
        'من الصفحة الرئيسية اضغط على زر «Create API key» الأزرق لإنشاء مفتاح جديد.',
    'guide_s3_t': '٣. أنشئ مشروعاً جديداً مجاناً',
    'guide_s3_d':
        'اختر «Create API key in new project» (أو اختر مشروعاً موجوداً) وسيتم توليد المفتاح فوراً.',
    'guide_s4_t': '٤. انسخ المفتاح',
    'guide_s4_d':
        'اضغط Copy لنسخ المفتاح (يبدأ عادةً بـ AIza… أو AQ.…).',
    'guide_s5_t': '٥. الصقه داخل Prompt Gemini',
    'guide_s5_d':
        'افتح الإعدادات ← خزنة مفاتيحك الخاصة ← الصق المفتاح واضغط (+). سيعمل معك فوراً!',
    'guide_tip':
        'معلومة مهمة: مفتاحك يُحفظ مشفّراً على جهازك فقط عبر Android Keystore ولا يطّلع عليه أحد، ويمكنك إضافة أكثر من مفتاح للتبديل التلقائي.',
    'guide_open_studio': 'افتح Google AI Studio الآن ↗',
    'guide_go_settings': 'لصق المفتاح في الإعدادات',

    // Follow Updates Sheet & In-App Self-Updater
    'updates_btn': 'متابعة التحديثات',
    'updates_title': 'تحديثات Prompt Gemini',
    'updates_sub':
        'افحص وحمّل التحديثات مباشرة من داخل البرنامج أو تابع القنوات الرسمية:',
    'updates_check_inapp_t': 'فحص التحديث المباشر داخل التطبيق',
    'updates_check_inapp_d': 'تحميل وتثبيت أحدث إصدار تلقائياً بدون فتح المتصفح',
    'updates_website_t': 'الموقع الرسمي (ByteAhmed)',
    'updates_website_d': 'تحميل أحدث نسخة من البرنامج ومعرفة كل الميزات الجديدة',
    'updates_wa_t': 'قناة الواتساب للتحديثات',
    'updates_wa_d': 'اشترك ليصلك إشعار فوري فور نزول أي إصدار جديد',
    'updates_wa_soon':
        'سيتم تفعيل رابط قناة الواتساب قريباً — يمكنك متابعة التحديثات الآن عبر الموقع الرسمي.',
    'upd_checking': 'جاري البحث عن تحديثات جديدة…',
    'upd_checking_server': 'جاري التحقق من وجود تحديثات من السيرفر…',
    'upd_server_failed_banner':
        'تعذّر التحقق من سيرفر التحديثات حالياً — يمكنك التحقق والتحديث مباشرة عبر الموقع الرسمي أو قناة الواتساب:',
    'upd_retry_server': 'إعادة الفحص من السيرفر',
    'updates_channels_action': 'قنوات التحديث',
    'upd_up_to_date': 'أنت تستخدم أحدث إصدار بالفعل (v{ver}) ✨',
    'upd_new_title': 'يتوفر تحديث جديد للبرنامج!',
    'upd_whats_new': 'ما الجديد في هذا الإصدار:',
    'upd_btn_now': 'تحديث مباشر الآن',
    'upd_btn_install_again': 'تثبيت التحديث الآن',
    'upd_btn_later': 'لاحقاً',
    'upd_btn_browser': 'فتح صفحة التحميل',
    'upd_downloading': 'جاري تحميل التحديث… {pct}%',
    'upd_installing': 'جاري فتح مثبّت أندرويد للتحديث…',
    'upd_perm_needed':
        'اسمح للبرنامج بالتثبيت من هذا المصدر في الشاشة التي فتحت، ثم ارجع واضغط «تثبيت التحديث الآن».',
    'upd_failed': 'تعذّر تحميل التحديث تلقائياً — يمكنك المحاولة مجدداً أو فتح صفحة التحميل.',
    'err_cloud_not_ready':
        'الخدمة السحابية غير مربوطة بعد — أضف مفتاحك الخاص المجاني من الإعدادات للعمل فوراً.',

    // Tab 1: Extract Studio
    'tab_extract_title': 'استخراج برومبت لـ Gemini',
    'source_image': 'الصورة الأصلية',
    'drop_title': 'أضف صورة لاستخراج البرومبت الخاص بها',
    'drop_sub': 'اختر من المعرض أو الكاميرا أو الصق أو شارك — تُضغط تلقائياً ≤ 400KB',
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
    'downloading_url': 'جاري تحميل وضغط الصورة…',
    'download_failed': 'تعذّر تحميل الصورة من الرابط:\n{err}',
    'load_failed': 'تعذّر فتح الصورة:\n{err}',
    'status_pasted': 'تم لصق الصورة وضغطها بنجاح!',
    'status_no_clip_img': 'لا توجد صورة أو رابط صورة في الحافظة حالياً.',
    'status_shared_received': 'تم استلام الصورة من المشاركة — جاهز للتوليد!',
    'status_shared_fusion': 'تم استلام الصورتين في استوديو دمج الهوية!',

    // Modes
    'mode_label': 'أسلوب الوصف لـ Gemini',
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
    'optimizing_step': 'جاري ضغط الصورة (≤ 400KB)…',
    'generated_prompt': 'البرومبت الناتج',
    'prompt_placeholder': 'سيظهر البرومبت الاحترافي الجاهز لـ Gemini هنا…',
    'copy': 'نسخ',
    'copied': 'تم النسخ!',
    'share': 'مشاركة',
    'save_txt': 'ملف .txt',
    'open_gemini': 'فتح في Gemini',
    'gemini_auto_hint_extract':
        'عند الضغط على «فتح في Gemini» سيتم إدراج البرومبت تلقائياً — كل ما عليك فعله هو رفع صورتك فقط داخل Gemini والضغط على زر الإدخال (الإرسال) ✨',
    'gemini_auto_hint_fusion':
        'عند الضغط على «فتح في Gemini» سيتم إدراج البرومبت تلقائياً — كل ما عليك فعله هو رفع صورتك الشخصية أولاً ثم الصورة المطلوبة والضغط على زر الإدخال (الإرسال) ✨',
    'fullscreen_read': 'قراءة كاملة',
    'undo': 'تراجع',
    'refine_expand': 'تفصيل أكثر',
    'refine_shorten': 'اختصار',
    'refine_gemini': 'تلميع لـ Gemini',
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
        'ارفع صورتك الشخصية + الصورة المطلوبة لتحصل على برومبت دمج جراحي يثبّت ملامحك الحقيقية 100% في Gemini.',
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
    'id_run_btn': 'توليد برومبت الدمج لـ Gemini',
    'id_analyzing': 'تحليل بيومتري للصورتين عبر {model}…',
    'id_result_title': 'برومبت الدمج الجاهز لـ Gemini',
    'id_audit_title': 'تدقيق تثبيت الهوية',
    'id_steps_title': 'طريقة التنفيذ في Gemini:',
    'id_step_1': 'اضغط زر «فتح في Gemini» لإدراج البرومبت تلقائياً (ويُنسخ احتياطياً)',
    'id_step_2': 'ارفع صورتك الشخصية أولاً ثم الصورة المطلوبة ثانياً داخل Gemini',
    'id_step_3': 'اضغط زر الإدخال (الإرسال) فقط واستمتع بالنتيجة!',
    'id_need_both': 'يرجى اختيار صورتك الشخصية (1) والصورة المطلوبة (2) أولاً.',
    'id_done_copied': 'تم تجهيز برومبت الدمج ونسخه تلقائياً!',
    'id_done_prompt': 'تم تجهيز برومبت الدمج بنجاح!',

    // Tab 3: History
    'history_title': 'السجل والمفضلة',
    'history_search': 'ابحث داخل البرومبتات أو النموذج…',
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
    'history_empty_sub':
        'ستُحفظ جميع البرومبتات التي تولّدها هنا تلقائياً مع صورها المصغرة.',
    'history_no_match': 'لا توجد نتائج مطابقة للبحث.',
    'history_restored': 'تم استرجاع البرومبت ونسخه إلى الحافظة!',
    'history_deleted': 'تم حذف العنصر من السجل',
    'just_now': 'الآن',
    'mins_ago': 'منذ {n} د',
    'hours_ago': 'منذ {n} س',
    'days_ago': 'منذ {n} يوم',

    // Tab 4: Settings & Personal Key Vault
    'settings_title': 'الإعدادات والمفاتيح',
    'settings_keys_sec': 'مفاتيحك الخاصة (Google Gemini API)',
    'settings_keys_sub':
        'اختياري — لتجاوز حد 4 صور يومياً · مشفّرة محلياً عبر Android Keystore',
    'settings_keys_empty_hint':
        'لا توجد مفاتيح خاصة مضافة بعد — يعمل التطبيق حالياً على الحصة المجانية (4 صور/يوم). أضف مفتاحك الخاص المجاني في أي وقت لاستخدام مفتوح!',
    'settings_test_all': 'فحص الكل',
    'settings_paste_bulk': 'لصق متعدد',
    'settings_remove_invalid': 'حذف غير الصالح',
    'settings_add_key': 'إضافة مفتاح خاص',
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
    'settings_model_sec': 'نماذج Gemini المجانية المُختبَرة',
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
    'about_sec': 'عن البرنامج والتحديثات',
    'about_sub':
        'استوديو تحويل الصور إلى برومبت احترافي ودمج الهوية بالذكاء الاصطناعي لـ Google Gemini',
    'about_guide_title': 'دليل الاستخدام السريع',
    'about_step1_t': '١. ابدأ فوراً بـ 4 صور مجانية يومياً أو أضف مفتاحك الخاص',
    'about_step1_d':
        'يتيح لك البرنامج 4 صور مجانية يومياً تتجدد الساعة 12 منتصف الليل بتوقيت المحيط الهادئ، ويمكنك إضافة مفتاحك المجاني من Google AI Studio لاستخدام غير محدود.',
    'about_step2_t': '٢. استخرج برومبت من أي صورة بضغطة زر',
    'about_step2_d':
        'اختر صورة أو شاركها إلى Prompt Gemini (تُضغط تلقائياً ≤ 400KB)، ثم اضغط «فتح في Gemini» ليُدرج البرومبت تلقائياً؛ ارفع الصورة فقط واضغط إرسال!',
    'about_step3_t': '٣. ضع نفسك في أي صورة بدقة 100%',
    'about_step3_d':
        'ارفع صورتك الواضحة + الصورة المطلوبة، اضغط «فتح في Gemini»، ارفع الصورتين بنفس الترتيب واضغط إرسال.',
    'about_dev_name': 'م. أحمد عماد — ByteAhmed',
    'about_dev_role': 'مهندس برمجيات ومؤسس استوديو ByteAhmed',
    'about_dev_bio':
        'متخصص في هندسة وتطوير تطبيقات خفيفة وسريعة تحترم الخصوصية وأدوات الذكاء الاصطناعي الاحترافية بواجهات عصرية تدعم العربية والإنجليزية.',
    'about_updates_note':
        'تابع أحدث إصدارات وتحديثات Prompt Gemini عبر الموقع الرسمي لـ ByteAhmed أو قناة الواتساب الرسمية.',
    'about_btn_website': 'الموقع الرسمي',
    'about_btn_youtube': 'قناة اليوتيوب',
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
    'ok_btn': 'حسناً',
  },
  'en': <String, String>{
    // Navigation Tabs
    'nav_extract': 'Extract',
    'nav_identity': 'Identity',
    'nav_history': 'History',
    'nav_settings': 'Settings',

    // Onboarding
    'onboard_badge': 'Mobile Gemini Prompt Studio',
    'onboard_title': 'Welcome to\nPrompt Gemini',
    'onboard_sub':
        'Turn any photo into a precision Google Gemini prompt, or place yourself into any photo with 100% real-face fidelity — lightweight and silky-smooth on every phone.',
    'onboard_feat_quota': '4 free images daily ready immediately — zero setup required',
    'onboard_feat_compress': 'Automatic <= 400KB image compression for low tokens & high speed',
    'onboard_feat_gemini': 'One-tap Open in Gemini with automatic prompt insertion',
    'onboard_start_free': 'Start Free Now (4 images/day)',
    'onboard_add_own_key_toggle': 'Or add your own Gemini key (unlimited)',
    'onboard_how_to_get_key': 'How to get a free API key? (Step-by-step)',
    'onboard_step1': '1. Get a free API key from Google AI Studio',
    'onboard_step2': '2. Paste it below — encrypted locally on your phone',
    'onboard_get_key': 'Get Free API Key ↗',
    'onboard_test_start': 'Verify Key & Launch',
    'onboard_skip': 'Continue with Free Quota (4/day)',
    'onboard_key_ok': 'Key verified ({ms}ms) — launching studio…',
    'onboard_key_bad': 'Invalid key or verification failed',

    // Daily Quota & Key Mode
    'quota_pill_free': '{rem}/{total}',
    'quota_pill_personal': 'My Key',
    'quota_sheet_title': 'Daily Quota & API Source',
    'quota_mode_free_title': 'App Free Daily Quota',
    'quota_mode_free_desc': '{rem} of {total} free images remaining today',
    'quota_mode_personal_title': 'Personal Key Active',
    'quota_mode_personal_desc':
        'Using your own Google Gemini API key (no 4 images/day app cap)',
    'quota_reset_line':
        'Resets daily at {time} your local time (in {remaining})',
    'quota_reset_pacific_note':
        'Counter resets daily at 12:00 AM Pacific Time, automatically converted to your local country timezone',
    'quota_upgrade_title': 'Want unlimited access with zero wait?',
    'quota_upgrade_desc':
        'Create a 100% free Google AI Studio API key (no credit card needed) to bypass the 4/day app limit and avoid shared rate limits.',
    'quota_btn_add_own_key': 'Add My Personal Key',
    'quota_btn_guide': 'How to Get a Free Key (Guide)',
    'quota_switch_personal': 'Use my personal keys (bypass 4/day limit)',

    // Smart API Error Recognition & Own-Key Suggestion Sheet
    'suggest_limit_title': 'Daily Free Quota Reached (4/4)',
    'suggest_limit_body':
        'You have used all 4 free daily images from the app quota. Add your own free Google Gemini API key to keep generating immediately!',
    'suggest_rate_title': 'Too Many Requests (API Rate Limit)',
    'suggest_rate_body':
        'The API is currently experiencing high request traffic (429). We recommend adding your own free Google Gemini key for fast, uninterrupted usage.',
    'suggest_daily_title': 'Daily API Quota Exhausted',
    'suggest_daily_body':
        'The daily API request limit has been reached. Add your own free key from Google AI Studio to continue right away without waiting!',
    'suggest_busy_title': 'Service Temporarily Busy',
    'suggest_busy_body':
        'Unable to complete the request via built-in keys right now. Add your own free Gemini key for direct, reliable access.',
    'err_network': 'No internet connection — check your network and try again.',
    'err_network_prefix': 'Could not reach server',
    'err_network_cloud':
        'Could not reach server ({reason}) — check your connection/date or add your own free key in Settings.',
    'err_server': 'Google Gemini servers are temporarily busy — please retry shortly.',
    'err_safety':
        'Response was empty or blocked by safety filters — try another photo or wording.',
    'err_personal_key_invalid':
        'Your personal API key is invalid or expired — please check it in Settings.',

    // Step-by-step How-to-Get-Own-Key Guide
    'guide_title': 'How to Get a Free Gemini API Key',
    'guide_sub':
        'Official Google method — 100% free, no credit card required, takes under a minute:',
    'guide_s1_t': '1. Open Google AI Studio',
    'guide_s1_d':
        'Tap "Open Google AI Studio" below and sign in with your regular Google (Gmail) account.',
    'guide_s2_t': '2. Tap "Create API key"',
    'guide_s2_d':
        'Click the blue "Create API key" button at the top of the page.',
    'guide_s3_t': '3. Create in a new project (Free)',
    'guide_s3_d':
        'Choose "Create API key in new project" (or pick an existing one) to generate your key immediately.',
    'guide_s4_t': '4. Copy your key',
    'guide_s4_d':
        'Tap Copy on the generated key (starts with AIza… or AQ.…).',
    'guide_s5_t': '5. Paste it in Prompt Gemini',
    'guide_s5_d':
        'Go to Settings -> Your Personal Keys -> paste the key and tap (+). You are ready!',
    'guide_tip':
        'Privacy note: Your key is encrypted locally via Android Keystore and never leaves your phone. You can add multiple keys for automatic failover.',
    'guide_open_studio': 'Open Google AI Studio ↗',
    'guide_go_settings': 'Go to Settings to Paste Key',

    // Follow Updates Sheet & In-App Self-Updater
    'updates_btn': 'Follow Updates',
    'updates_title': 'Prompt Gemini Updates',
    'updates_sub':
        'Check & install updates directly inside the app or follow official channels:',
    'updates_check_inapp_t': 'Check for Direct In-App Update',
    'updates_check_inapp_d': 'Download & install the newest release without opening a browser',
    'updates_website_t': 'Official Website (ByteAhmed)',
    'updates_website_d': 'Download the newest APK release and view changelogs',
    'updates_wa_t': 'WhatsApp Updates Channel',
    'updates_wa_d': 'Instant alerts whenever a new app update drops',
    'updates_wa_soon':
        'WhatsApp channel link is coming soon — follow updates via the official website for now.',
    'upd_checking': 'Checking for updates…',
    'upd_checking_server': 'Checking server for new updates…',
    'upd_server_failed_banner':
        'Could not reach the update server right now — you can check & update via the official website or WhatsApp channel:',
    'upd_retry_server': 'Retry Server Check',
    'updates_channels_action': 'Channels',
    'upd_up_to_date': 'You are already on the latest version (v{ver}) ✨',
    'upd_new_title': 'A New Update Is Available!',
    'upd_whats_new': 'What’s New:',
    'upd_btn_now': 'Update Directly Now',
    'upd_btn_install_again': 'Install Downloaded Update',
    'upd_btn_later': 'Later',
    'upd_btn_browser': 'Open Download Page',
    'upd_downloading': 'Downloading update… {pct}%',
    'upd_installing': 'Launching Android installer…',
    'upd_perm_needed':
        'Allow installing updates from Prompt Gemini in the settings screen that opened, then tap "Install Downloaded Update".',
    'upd_failed': 'Could not download automatically — retry or open the release page.',
    'err_cloud_not_ready':
        'Cloud service is not linked yet — add your own free API key in Settings to generate immediately.',

    // Tab 1: Extract Studio
    'tab_extract_title': 'Extract Prompt for Gemini',
    'source_image': 'Source Image',
    'drop_title': 'Add a photo to extract its prompt',
    'drop_sub': 'Pick, capture, paste, or share — auto-compressed <= 400KB',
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
    'downloading_url': 'Downloading & compressing image…',
    'download_failed': 'Failed to fetch image from URL:\n{err}',
    'load_failed': 'Could not load image:\n{err}',
    'status_pasted': 'Image pasted & compressed successfully!',
    'status_no_clip_img': 'No image or image URL found in clipboard.',
    'status_shared_received': 'Shared image received — ready to generate!',
    'status_shared_fusion': 'Both shared photos loaded into Identity Studio!',

    // Modes
    'mode_label': 'Gemini Prompt Mode',
    'mode_sheet_title': 'Select Analysis & Prompt Mode',
    'mode_exact_replica': 'Exact Replica (1:1)',
    'mode_exact_replica_desc':
        'Full visual clone including face, hair, expression, wardrobe, lighting & scene.',
    'mode_identity_lock': 'Gemini Identity-Lock (My Face)',
    'mode_identity_lock_desc':
        'Best when attaching your own face photo in Gemini — locks pose, outfit & lighting without describing face or hair.',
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
    'optimizing_step': 'Compressing image (<= 400KB)…',
    'generated_prompt': 'Generated Prompt',
    'prompt_placeholder': 'Your ready-to-use Gemini prompt will appear here…',
    'copy': 'Copy',
    'copied': 'Copied!',
    'share': 'Share',
    'save_txt': 'Export .txt',
    'open_gemini': 'Open in Gemini',
    'gemini_auto_hint_extract':
        'Tap "Open in Gemini" to insert the prompt automatically — simply attach your photo inside Gemini and press Send ✨',
    'gemini_auto_hint_fusion':
        'Tap "Open in Gemini" to insert the prompt automatically — just attach your photo 1st, target photo 2nd, and press Send ✨',
    'fullscreen_read': 'Full View',
    'undo': 'Undo',
    'refine_expand': 'More Detail',
    'refine_shorten': 'Shorter',
    'refine_gemini': 'Polish Gemini',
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
        'Upload your clear face photo + target scene photo to generate a surgical 2-photo fusion prompt for Google Gemini.',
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
    'id_steps_title': 'How to run inside Google Gemini:',
    'id_step_1': 'Tap "Open in Gemini" to insert the prompt automatically (also copied)',
    'id_step_2': 'Attach Your Photo 1st, then Target Photo 2nd inside Gemini',
    'id_step_3': 'Press Send and enjoy your result!',
    'id_need_both': 'Please upload BOTH your photo (1) and target photo (2) first.',
    'id_done_copied': '2-Photo fusion prompt ready & auto-copied!',
    'id_done_prompt': '2-Photo fusion prompt ready!',

    // Tab 3: History
    'history_title': 'History & Favorites',
    'history_search': 'Search prompts or models…',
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
    'settings_title': 'Settings & Keys',
    'settings_keys_sec': 'Your Personal Gemini API Keys',
    'settings_keys_sub':
        'Optional — bypass 4/day limit · Encrypted locally via Android Keystore',
    'settings_keys_empty_hint':
        'No personal keys added yet — you are using the free built-in quota (4 images/day). Add your own free key anytime for unlimited usage!',
    'settings_test_all': 'Test All',
    'settings_paste_bulk': 'Bulk Paste',
    'settings_remove_invalid': 'Remove Invalid',
    'settings_add_key': 'Add Personal Key',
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
    'about_sec': 'About & Updates',
    'about_sub':
        'AI Image-to-Prompt & 1:1 Biometric Identity Fusion Studio tailored for Google Gemini',
    'about_guide_title': 'Quick Start Guide',
    'about_step1_t': '1. Start Free (4 Images/Day) or Add Your Own Key',
    'about_step1_d':
        'Get 4 free images daily resetting at 12:00 AM Pacific Time (shown in your local time), or add your free Google AI Studio key for unlimited access.',
    'about_step2_t': '2. Extract a Gemini Prompt from Any Photo',
    'about_step2_d':
        'Pick, capture, paste, or share any image into Prompt Gemini (auto-compressed <= 400KB), then tap "Open in Gemini" — attach your photo and press Send!',
    'about_step3_t': '3. Put Yourself in Any Photo (100% Accuracy)',
    'about_step3_d':
        'Upload your clear portrait + target photo, tap "Open in Gemini", attach both photos in order, and press Send.',
    'about_dev_name': 'Eng. Ahmed Emad — ByteAhmed',
    'about_dev_role': 'Software Engineer & Founder of ByteAhmed',
    'about_dev_bio':
        'Building fast, lightweight, privacy-first software and practical AI tools with clean architecture and polished bilingual interfaces.',
    'about_updates_note':
        'Follow official Prompt Gemini releases and updates on the ByteAhmed website or official WhatsApp channel.',
    'about_btn_website': 'Website',
    'about_btn_youtube': 'YouTube Channel',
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
    'ok_btn': 'OK',
  },
};
