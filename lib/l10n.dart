/// الترجمة: العربية هي النص الأساسي، والإنجليزية بجدول مقابل.
/// القاعدة: الإنجليزية أولًا ثم العربية في النصوص الثنائية.
String appLanguage = 'ar';

bool get isEnglish => appLanguage == 'en';

/// يرجّع النص بالإنجليزية إذا كانت اللغة إنجليزية وله مقابل، وإلا يرجّع العربي.
String tr(String ar) {
  if (appLanguage != 'en') return ar;
  return enStrings[ar] ?? ar;
}

/// النص الثنائي: إنجليزي أولًا ثم عربي.
String bilingual(String ar) => '${tr(ar)}\n$ar';

const Map<String, String> enStrings = {
  // عام
  'احفظ': 'Save',
  'تم الحفظ': 'Saved',
  'إلغاء': 'Cancel',
  'إضافة': 'Add',
  'أضف': 'Add',
  'حذف': 'Delete',
  'رجوع': 'Back',
  'التالي': 'Next',
  'ابدأ': 'Start',
  'افتح': 'Open',
  'انسخ': 'Copy',
  'إزالة': 'Remove',
  'تحقّق': 'Verify',
  'امسح': 'Erase',
  'رجّع': 'Restore',
  'اقرأ': 'Read',

  // التنقل
  'الاستوديو': 'Studio',
  'المفاتيح': 'Keys',
  'الحدود': 'Limits',
  'الرئيسية': 'Home',

  // الإعدادات
  'الإعدادات': 'Settings',
  'اللغة': 'Language',
  'لغة الواجهة': 'Interface language',
  'العربية': 'Arabic',
  'الصوت': 'Sound',
  'اقرأ الأجوبة بصوت': 'Read answers aloud',
  'كتم كل الأصوات': 'Mute all sound',
  'موسيقى الخلفية': 'Background music',
  'المشاريع — تصدير واستيراد': 'Projects — export and import',
  'مسح البيانات': 'Delete data',
  'امسح كل البيانات': 'Erase all data',
  'امسح كل البيانات؟': 'Erase all data?',
  'تم مسح كل شيء.': 'Everything has been erased.',
  'عن التطبيق': 'About',
  'الإصدار': 'Version',
  'تراخيص الأصول المرفقة': 'Bundled asset licences',
  'انسخ JSON': 'Copy JSON',
  'استرجع من GitHub': 'Restore from GitHub',
  'استورد مشروعًا': 'Import a project',
  'موديلاتك': 'Your models',
  'أضف موديلًا': 'Add a model',
  'الاسم الظاهر': 'Display name',
  'العنوان (Base URL)': 'Base URL',
  'المفتاح': 'API key',
  'معرّف الموديل': 'Model id',
  'أعِد الافتراضي': 'Reset to default',
  'مستودع الكود (عام)': 'Source repository (public)',
  'مستودع أعمالك (خاص)': 'Your work repository (private)',
  'أي مزوّد يخدم أي قسم': 'Which provider serves which department',
  'استورد مشروع': 'Import a project',
  'الصق نص مشروع صدّرته من قبل': 'Paste a project you exported earlier',

  // الرئيسية
  'استوديو الألعاب': 'Game Studio',
  'خمسة أقسام، وأربعة مزوّدين، ومشروع واحد يسير بالترتيب.':
      'Five departments, four providers, one project moving in order.',
  'مشروع جديد': 'New project',
  'مكتبة الأصول وتراخيصها': 'Asset library and licences',
  'الأقسام الخمسة': 'The five departments',
  'المشاريع': 'Projects',
  'اسم اللعبة': 'Game name',
  'الفكرة': 'Idea',
  'بلا سقف': 'No cap',
  'في نسخة أحدث': 'Newer version available',

  // المشروع
  'توجيهك لهذا القسم': 'Your direction for this department',
  'اكتب أو تحدّث — يُحفظ وينتقل مع كل إعادة بناء':
      'Type or speak — saved and carried into every rebuild',
  'شغّل هذا القسم بمفرده': 'Run this department alone',
  'أعد بناء الكل': 'Rebuild everything',
  'أعد بناء الكل من البداية': 'Rebuild everything from the start',
  'شغّل الأقسام الخمسة': 'Run the five departments',
  'قيد التشغيل…': 'Running…',
  'ملفات هذا القسم': 'This department’s files',
  'أضف ملفًا': 'Add a file',
  'ورقة الأسلوب': 'Style sheet',
  'ورقة الأسلوب والصورة المرجعية (مشتركة)':
      'Style sheet and reference image (shared)',
  'مراجعة الأقسام (٥ طلبات كحد أقصى)': 'Department review (5 calls max)',
  'المراجعة قيد التشغيل…': 'Review running…',
  'بناء APK على GitHub': 'Build the APK on GitHub',
  'ابنِ على GitHub': 'Build on GitHub',
  'يجب أن ينتهي قسم البرمجة أولًا': 'The code department must finish first',
  'رابط الـAPK': 'APK link',
  'انسخ الرابط': 'Copy link',
  'انسخ السجل': 'Copy log',
  'ملفات هذا البناء': 'Files from this build',
  'كل ملف يُفتح على الهاتف مباشرة.': 'Each file opens on the phone directly.',
  'التطبيق (APK)': 'The app (APK)',
  'نزّله وثبّته على الهاتف': 'Download and install it on the phone',
  'حزمة Play (AAB)': 'Play bundle (AAB)',
  'هذا الملف يُرفع على Play Console': 'This is the file uploaded to Play Console',
  'الكود المصدري': 'Source code',
  'كل ملفات المشروع مضغوطة': 'All project files, zipped',
  'صفحة الإصدار': 'Release page',
  'كل الملفات مع سجل التغييرات': 'All files with the changelog',
  'حزمة رفع Play': 'Play submission pack',
  'الخطوات والنصوص المطلوبة': 'The required steps and copy',
  'البيان المشترك': 'Shared manifest',
  'الخطة قبل البدء': 'Plan before starting',
  'جديد': 'New',
  'تعديل': 'Revise',
  'بدون تغيير': 'No change',
  'جولات المراجعة': 'Review rounds',
  'النسخ المحفوظة': 'Saved versions',
  'التشخيص': 'Diagnosis',
  'حلّل الفشل بالعربية': 'Analyse the failure in Arabic',
  'أضفه إلى توجيه قسم البرمجة': 'Add it to the code department’s direction',
  'التفاصيل من المزوّد': 'Details from the provider',
  'نسخة تجريبية': 'Demo output',
  'بدون مفتاح · نسخة تجريبية': 'No key · demo output',

  // التهيئة الأولى
  'ما اسم اللعبة؟': 'What is the game called?',
  'اسم مؤقت، يمكنك تغييره لاحقًا.': 'A working name; you can change it later.',
  'اكتب الفكرة في جملتين': 'Write the idea in two sentences',
  'ماذا يفعل اللاعب؟ وما الهدف؟ والباقي على الأقسام.':
      'What does the player do, and what is the goal? The departments handle the rest.',
  'جاهز': 'Ready',
  'الاسم': 'Name',
  'السابق': 'Back',

  // سطر الخصوصية
  'كل شيء يبقى على هاتفك — لا يخرج منه شيء إلا عندما ترسله أنت.':
      'Everything stays on your phone. Nothing leaves it unless you send it.',

  // المكتبة
  'مكتبة الأصول': 'Asset library',
};
