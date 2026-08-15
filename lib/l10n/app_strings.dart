import 'app_language.dart';

/// Central UI copy for ku / ar / en. Keep audio logic out of here.
class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;

  String _t({required String ku, required String ar, required String en}) {
    return switch (lang) {
      AppLanguage.kurdish => ku,
      AppLanguage.arabic => ar,
      AppLanguage.english => en,
    };
  }

  // —— Chrome ——
  String get appTitle => _t(
        ku: 'دەنگسازی پڕۆ',
        ar: 'صانع الصوت برو',
        en: 'Dengsazi Pro',
      );

  String get settings => _t(ku: 'ڕێکخستنەکان', ar: 'الإعدادات', en: 'Settings');
  String get language => _t(ku: 'زمان', ar: 'اللغة', en: 'Language');
  String get languageHint => _t(
        ku: 'زمانی ڕووکار هەڵبژێرە',
        ar: 'اختر لغة الواجهة',
        en: 'Choose the interface language',
      );
  String get close => _t(ku: 'داخستن', ar: 'إغلاق', en: 'Close');

  String get file => _t(ku: 'فایل', ar: 'ملف', en: 'File');
  String get edit => _t(ku: 'دەستکاری', ar: 'تحرير', en: 'Edit');
  String get audio => _t(ku: 'دەنگ', ar: 'صوت', en: 'Audio');
  String get effect => _t(ku: 'ئێفێکت', ar: 'تأثير', en: 'Effect');
  String get effects => _t(ku: 'ئیفێکتەکان', ar: 'التأثيرات', en: 'Effects');

  String get importTooltip => _t(
        ku: 'هێنانی دەنگ یان ڤیدیۆ (تەنها دەنگ)',
        ar: 'استيراد صوت أو فيديو (الصوت فقط)',
        en: 'Import audio or video (audio only)',
      );

  String get scrollEffectsHint => _t(
        ku: 'بۆ چەپ و ڕاست بکێشە — ئێفێکتەکان',
        ar: 'اسحب يمينًا ويسارًا — التأثيرات',
        en: 'Swipe left and right — effects',
      );

  // —— Modules ——
  String get noise =>
      _t(ku: 'لابردنی دەنگەدەنگ', ar: 'إزالة الضوضاء', en: 'Noise removal');
  String get reverb => _t(ku: 'ڕێڤێرب', ar: 'صدى المكان', en: 'Reverb');
  String get echo => _t(ku: 'ئیکۆ', ar: 'صدى', en: 'Echo');
  String get bass => _t(ku: 'بەیس', ar: 'جهير', en: 'Bass');
  String get treble => _t(ku: 'تڕێبڵ', ar: 'حدة', en: 'Treble');

  String get feedback => _t(ku: 'گەڕانەوە', ar: 'تغذية راجعة', en: 'Feedback');
  String get time => _t(ku: 'کات', ar: 'زمن', en: 'Time');
  String get level => _t(ku: 'ئاست', ar: 'مستوى', en: 'Level');
  String get lowMid => _t(ku: 'نزم-ناوەند', ar: 'منخفض-وسط', en: 'Low-mid');
  String get bassFreq => _t(ku: 'فرێک', ar: 'تردد', en: 'Freq');
  String get bassDepth => _t(ku: 'قووڵایی', ar: 'عمق', en: 'Depth');
  String get highMid => _t(ku: 'بەرز-ناوەند', ar: 'مرتفع-وسط', en: 'High-mid');
  String get brilliance =>
      _t(ku: 'درەوشانەوە', ar: 'لمعان', en: 'Brilliance');
  String get noiseReduction =>
      _t(ku: 'لابردن', ar: 'تقليل', en: 'Reduction');
  String get voiceProtect =>
      _t(ku: 'پاراستنی دەنگ', ar: 'حماية الصوت', en: 'Voice');
  String get hissHum => _t(ku: 'هیس', ar: 'هسيس', en: 'Hiss');

  // —— Master / transport ——
  String get masterVolume =>
      _t(ku: 'دەنگی گشتی', ar: 'مستوى الصوت', en: 'Master volume');
  String get exportFormatTitle =>
      _t(ku: 'شێوازی خەزنکردن', ar: 'صيغة التصدير', en: 'Export format');
  String get exportFormatHint => _t(
        ku: 'فۆرماتی فایل دوای پرۆسێس هەڵبژێرە',
        ar: 'اختر صيغة الملف بعد المعالجة',
        en: 'Choose the processed file format',
      );
  String get formatMp3 => 'MP3';
  String get formatWav => 'WAV';
  String get formatMp3Hint => _t(
        ku: 'قەبارەی بچووک — گونجاو بۆ شەیر',
        ar: 'حجم أصغر — مناسب للمشاركة',
        en: 'Smaller size — good for sharing',
      );
  String get formatWavHint => _t(
        ku: 'کوالێتی تەواو بێ پەستاندن',
        ar: 'جودة كاملة بدون ضغط',
        en: 'Full quality, uncompressed',
      );
  String exportLabel(String format) => _t(
        ku: 'خەزنکردن $format',
        ar: 'حفظ $format',
        en: 'Export $format',
      );
  String get exportMp3 => exportLabel('MP3');
  String savingFormat(String format) => _t(
        ku: 'خەزنکردنی $format',
        ar: 'حفظ $format',
        en: 'Saving $format',
      );
  String get savingMp3 => savingFormat('MP3');
  String get processing =>
      _t(ku: 'پرۆسێس...', ar: 'جارٍ المعالجة...', en: 'Processing…');
  String get play => _t(ku: 'لێدان', ar: 'تشغيل', en: 'Play');
  String get pause => _t(ku: 'وەستان', ar: 'إيقاف مؤقت', en: 'Pause');
  String get stop => _t(ku: 'ستۆپ', ar: 'إيقاف', en: 'Stop');
  String get loopOn => _t(
        ku: 'لوپ هەڵکراوە — دووبارە دەبێتەوە',
        ar: 'التكرار مفعّل',
        en: 'Loop on',
      );
  String get loopOff => _t(
        ku: 'لوپ — دووبارەکردنەوەی لێدان',
        ar: 'تفعيل التكرار',
        en: 'Loop playback',
      );
  String get fxBypassHold => _t(
        ku: 'دەست هۆڵد بکە: دەنگی ئەسڵی (بێ فلتەر و ئێفێکت). بەردە بۆ گەڕانەوە',
        ar: 'اضغط مع الاستمرار: الصوت الأصلي بدون تأثيرات. أفلت للعودة',
        en: 'Hold: original (no FX). Release to hear effects again',
      );

  // —— Export ——
  String elapsed(String t) => _t(
        ku: 'تێپەڕبوو: $t',
        ar: 'المُنقضي: $t',
        en: 'Elapsed: $t',
      );
  String etaElapsed(String eta, String elapsed) => _t(
        ku: 'ماوەی تەخمینی: $eta   |   تێپەڕبوو: $elapsed',
        ar: 'المتبقي تقريبًا: $eta   |   المُنقضي: $elapsed',
        en: 'ETA: $eta   |   Elapsed: $elapsed',
      );
  String get webRealtimeNote => _t(
        ku: 'فایلی زۆر گەورە لە وێب بە کاتی ڕاستەقینە تۆمار دەکرێت.',
        ar: 'الملفات الكبيرة على الويب تُسجَّل بالوقت الفعلي.',
        en: 'Large web files are recorded in real time.',
      );

  // —— Effects picker ——
  String get categoryQuran =>
      _t(ku: 'قورئان و تەلاوة', ar: 'قرآن وتلاوة', en: 'Quran & tilawah');
  String get categoryNasheed =>
      _t(ku: 'سرود و دەنگەوەر', ar: 'أناشيد وصوت', en: 'Nasheed & voice');
  String get catQuran => _t(ku: 'قورئان', ar: 'قرآن', en: 'Quran');
  String get catNasheed => _t(ku: 'سرود', ar: 'نشيد', en: 'Nasheed');

  String get presetQuran =>
      _t(ku: 'قورئان خوێندن', ar: 'تلاوة القرآن', en: 'Quran recitation');
  String get presetQuranSub => _t(
        ku: 'تەلاوةی ستۆدیۆ — دەنگی مرۆڤ پارێزراو، ڕێڤێربی سووک',
        ar: 'تلاوة استوديو — صوت محفوظ وصدى خفيف',
        en: 'Studio tilawah — protected voice, light reverb',
      );
  String get presetMosque =>
      _t(ku: 'هۆڵی مزگەوت', ar: 'قاعة المسجد', en: 'Mosque hall');
  String get presetMosqueSub => _t(
        ku: 'بۆشایی گەورە و دەنگدانەوەی سروشتی وەک ناو مزگەوت',
        ar: 'فضاء واسع وصدى طبيعي كداخل المسجد',
        en: 'Wide space and natural mosque-like decay',
      );
  String get presetDome =>
      _t(ku: 'قوببەی گەورە', ar: 'القبة الكبيرة', en: 'Grand dome');
  String get presetDomeSub => _t(
        ku: 'قووڵترین بۆشایی — دەنگدانەوەی درێژ و گەورە',
        ar: 'أعمق فضاء — صدى طويل وواسع',
        en: 'Deepest space — long, grand decay',
      );
  String get presetIntimate =>
      _t(ku: 'تەلاوةی نزیک', ar: 'تلاوة قريبة', en: 'Intimate tilawah');
  String get presetIntimateSub => _t(
        ku: 'دەنگی نزیک و ڕوون — بۆشایی زۆر بچووک',
        ar: 'صوت قريب وواضح — فضاء صغير جدًا',
        en: 'Close, clear voice — very small room',
      );
  String get presetClear =>
      _t(ku: 'ڕوون و پاک', ar: 'واضح ونظيف', en: 'Clear & clean');
  String get presetClearSub => _t(
        ku: 'پاککردنەوەی توند بۆ تۆماری مۆبایل و نۆیسی زۆر',
        ar: 'تنظيف قوي لتسجيلات الهاتف والضوضاء الكثيرة',
        en: 'Strong cleanup for phone recordings and heavy noise',
      );
  String get presetNasheed =>
      _t(ku: 'سرود وتن', ar: 'نشيد وغناء', en: 'Nasheed vocal');
  String get presetNasheedSub => _t(
        ku: 'گەرمی، قووڵایی و بۆشایی بۆ دەنگەوەر و سرود',
        ar: 'دفء وعمق وفضاء للصوت والنشيد',
        en: 'Warmth, depth and space for vocals & nasheed',
      );

  String effectLabel(String title) => _t(
        ku: 'ئیفێکتی $title',
        ar: 'تأثير $title',
        en: '$title effect',
      );

  // —— Projects ——
  String get projects => _t(ku: 'پرۆژەکان', ar: 'المشاريع', en: 'Projects');
  String get projectsHint => _t(
        ku: 'پرۆژەی نوێ، خەزنکردن، یان کردنەوەی پرۆژە خەزنکراوەکان',
        ar: 'مشروع جديد أو حفظ أو فتح المشاريع المحفوظة',
        en: 'New, save, or browse saved projects',
      );
  String get browseProjects =>
      _t(ku: 'پرۆژەکان', ar: 'المشاريع', en: 'Projects');
  String get browseProjectsHint => _t(
        ku: 'پرۆژە خەزنکراوەکان ببینە — ئێکسپۆرت و هاوردە',
        ar: 'عرض المحفوظة — تصدير واستيراد',
        en: 'View saved projects — export & import',
      );
  String get newProject =>
      _t(ku: 'پرۆژەی نوێ', ar: 'مشروع جديد', en: 'New project');
  String get openProject =>
      _t(ku: 'کردنەوە', ar: 'فتح', en: 'Open');
  String get saveProject =>
      _t(ku: 'خەزنکردنی پرۆژە', ar: 'حفظ المشروع', en: 'Save project');
  String get deleteProject =>
      _t(ku: 'سڕینەوە', ar: 'حذف', en: 'Delete');
  String get projectName =>
      _t(ku: 'ناوی پرۆژە', ar: 'اسم المشروع', en: 'Project name');
  String get projectNameHint => _t(
        ku: 'ناوێک بنووسە…',
        ar: 'اكتب اسمًا…',
        en: 'Enter a name…',
      );
  String get noProjectsYet => _t(
        ku: 'هێشتا پرۆژەیەک نییە',
        ar: 'لا توجد مشاريع بعد',
        en: 'No projects yet',
      );
  String get projectsUnavailable => _t(
        ku: 'پرۆژەکان تەنها لە مۆبایل/دێسکتۆپ بەردەستن',
        ar: 'المشاريع متاحة على الجوال/سطح المكتب فقط',
        en: 'Projects are available on mobile/desktop only',
      );
  String get create => _t(ku: 'دروستکردن', ar: 'إنشاء', en: 'Create');
  String get cancel => _t(ku: 'هەڵوەشاندنەوە', ar: 'إلغاء', en: 'Cancel');
  String get currentProject =>
      _t(ku: 'پرۆژەی ئێستا', ar: 'المشروع الحالي', en: 'Current project');
  String get confirmDeleteProject => _t(
        ku: 'دڵنیایت لە سڕینەوەی ئەم پرۆژەیە؟',
        ar: 'هل أنت متأكد من حذف هذا المشروع؟',
        en: 'Delete this project?',
      );
  String get exportProject =>
      _t(ku: 'ئێکسپۆرتی پرۆژە', ar: 'تصدير المشروع', en: 'Export project');
  String get importProject =>
      _t(ku: 'هاوردەکردنی پرۆژە', ar: 'استيراد مشروع', en: 'Import project');
  String get exportProjectHint => _t(
        ku: 'پاکێجی تەواو (.dang): ئیفێکت + دەنگ',
        ar: 'حزمة كاملة (.dang): تأثيرات + صوت',
        en: 'Full package (.dang): effects + audio',
      );
  String get savedProjectsTitle =>
      _t(ku: 'پرۆژە خەزنکراوەکان', ar: 'المشاريع المحفوظة', en: 'Saved projects');
  String get projectDetails =>
      _t(ku: 'وردەکاری', ar: 'التفاصيل', en: 'Details');
  String get withAudio =>
      _t(ku: 'لەگەڵ دەنگ', ar: 'مع صوت', en: 'With audio');
  String get effectsOnly =>
      _t(ku: 'تەنها ئیفێکت', ar: 'تأثيرات فقط', en: 'Effects only');
  String get closeDetails => _t(ku: 'داخستن', ar: 'إغلاق', en: 'Close');

  // —— Auth / subscription ——
  String get loginTitle =>
      _t(ku: 'چوونەژوورەوە', ar: 'تسجيل الدخول', en: 'Sign in');
  String get welcomeTitle =>
      _t(ku: 'بەخێر هاتنت', ar: 'أهلاً بك', en: 'Welcome');
  String get welcomeShort =>
      _t(ku: 'بەخێربێت', ar: 'أهلاً بك', en: 'Welcome');
  String get welcomeSubtitle => _t(
        ku: 'بۆ دەستکاریکردنی دەنگ بە شێوەیەکی پرۆفیشناڵ',
        ar: 'لتحرير الصوت باحترافية',
        en: 'For professional audio editing',
      );
  String get loginSubtitle => _t(
        ku: 'بە هەژماری پێدراو بچۆ ژوورەوە',
        ar: 'استخدم الحساب الممنوح لك',
        en: 'Use the account provided to you',
      );
  String get emailLabel =>
      _t(ku: 'ئیمەیڵ', ar: 'البريد الإلكتروني', en: 'Email');
  String get passwordLabel =>
      _t(ku: 'وشەی نهێنی', ar: 'كلمة المرور', en: 'Password');
  String get loginButton =>
      _t(ku: 'چوونەژوورەوە', ar: 'تسجيل الدخول', en: 'Sign in');
  String get forgotPassword => _t(
        ku: 'وشەی نهێنیت لەبیرکردووە؟',
        ar: 'نسيت كلمة المرور؟',
        en: 'Forgot password?',
      );
  String get forgotPasswordTitle => _t(
        ku: 'گەڕاندنەوەی وشەی نهێنی',
        ar: 'إعادة تعيين كلمة المرور',
        en: 'Reset password',
      );
  String get sendResetLink =>
      _t(ku: 'ناردنی لینک', ar: 'إرسال الرابط', en: 'Send link');
  String get resetEmailSent => _t(
        ku: 'ئەگەر هەژمارەکە هەبێت، لینکی گەڕاندنەوە نێردرا.',
        ar: 'إن وُجد الحساب، تم إرسال رابط إعادة التعيين.',
        en: 'If the account exists, a reset link was sent.',
      );
  String get fieldRequired =>
      _t(ku: 'پێویستە', ar: 'مطلوب', en: 'Required');
  String get emailInvalid => _t(
        ku: 'ئیمەیڵ دروست نییە',
        ar: 'بريد غير صالح',
        en: 'Invalid email',
      );
  String get loginErrorCredentials => _t(
        ku: 'ئیمەیڵ یان وشەی نهێنی هەڵەیە.',
        ar: 'البريد أو كلمة المرور غير صحيحة.',
        en: 'Incorrect email or password.',
      );
  String get loginErrorNetwork => _t(
        ku: 'پەیوەندی ئینتەرنێت نییە.',
        ar: 'لا يوجد اتصال بالإنترنت.',
        en: 'No internet connection.',
      );
  String get loginErrorDeviceLimit => _t(
        ku: 'گەیشتیتە سنووری ئامێرەکان. یەکێک لاببە یان پەیوەندی بە پشتگیری بکە.',
        ar: 'وصلت لحد الأجهزة. أزل جهازاً أو تواصل مع الدعم.',
        en: 'Device limit reached. Remove a device or contact support.',
      );
  String get loginErrorDeviceRevoked => _t(
        ku: 'ئەم ئامێرە قەدەغە کراوە.',
        ar: 'هذا الجهاز محظور.',
        en: 'This device has been revoked.',
      );
  String get loginErrorGeneric => _t(
        ku: 'چوونەژوورەوە سەرکەوتوو نەبوو. دووبارە هەوڵبدە.',
        ar: 'تعذر تسجيل الدخول. حاول مجدداً.',
        en: 'Sign-in failed. Please try again.',
      );
  String get logout =>
      _t(ku: 'دەرچوون', ar: 'تسجيل الخروج', en: 'Log out');
  String get subscriptionExpiredTitle => _t(
        ku: 'مۆڵەت بەسەرچوو',
        ar: 'انتهت الاشتراك',
        en: 'Subscription expired',
      );
  String get subscriptionExpiredBody => _t(
        ku: 'مۆڵەتی ساڵانەت بەسەرچووە. بۆ بەردەوامبوون پەیوەندی بە بەڕێوەبەر بکە.',
        ar: 'انتهت صلاحية اشتراكك السنوي. تواصل مع المسؤول للتجديد.',
        en: 'Your annual license has expired. Contact the admin to renew.',
      );
  String get accountSuspendedTitle => _t(
        ku: 'هەژمار ڕاگیراوە',
        ar: 'الحساب معلّق',
        en: 'Account suspended',
      );
  String get accountSuspendedBody => _t(
        ku: 'هەژمارەکەت ڕاگیراوە. پەیوەندی بە پشتگیری بکە.',
        ar: 'تم تعليق حسابك. تواصل مع الدعم.',
        en: 'Your account is suspended. Contact support.',
      );
  String get retryCheck =>
      _t(ku: 'دووبارە پشکنین', ar: 'إعادة التحقق', en: 'Check again');
  String get supabaseNotConfiguredTitle => _t(
        ku: 'ڕێکخستنی Supabase',
        ar: 'إعداد Supabase',
        en: 'Supabase setup',
      );
  String get supabaseNotConfiguredBody => _t(
        ku: 'SUPABASE_URL و SUPABASE_ANON_KEY لە ڕێگەی --dart-define دابنێ، و SQLی supabase/migrations جێبەجێ بکە.',
        ar: 'عيّن SUPABASE_URL و SUPABASE_ANON_KEY عبر --dart-define ونفّذ SQL.',
        en: 'Set SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define and run the SQL migration.',
      );
  String get supabaseNotConfigured => _t(
        ku: 'Supabase ڕێکنەخراوە.',
        ar: 'Supabase غير مُعد.',
        en: 'Supabase is not configured.',
      );
  String get accountSection =>
      _t(ku: 'هەژمار', ar: 'الحساب', en: 'Account');

  String get appearance =>
      _t(ku: 'ڕووکار', ar: 'المظهر', en: 'Appearance');
  String get appearanceHint => _t(
        ku: 'مۆدی ڕووناک یان تاریک',
        ar: 'الوضع الفاتح أو الداكن',
        en: 'Light or dark mode',
      );
  String get themeLight =>
      _t(ku: 'ڕووناک', ar: 'فاتح', en: 'Light');
  String get themeDark =>
      _t(ku: 'تاریک', ar: 'داكن', en: 'Dark');
}
