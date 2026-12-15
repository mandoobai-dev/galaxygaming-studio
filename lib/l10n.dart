import 'package:flutter/widgets.dart';

/// الترجمة: العربية هي النص الأساسي، والإنجليزية بجدول مقابل.
/// القاعدة: الإنجليزية أولًا ثم العربية في النصوص الثنائية.
String appLanguage = 'ar';

bool get isEnglish => appLanguage == 'en';

/// يرجّع النص بالإنجليزية إذا كانت اللغة إنجليزية وله مقابل، وإلا يرجّع العربي.
///
/// الترتيب: مقابل حرفي، ثم نمط فيه قيمة متغيّرة، ثم العربي كما هو.
String tr(String ar) {
  if (appLanguage != 'en') return ar;
  final exact = enStrings[ar];
  if (exact != null) return exact;
  return _fromPattern(ar) ?? ar;
}

/// الأنماط مُجمّعة مرة واحدة: مفتاح عربي فيه «» مكان القيمة، وإنجليزي فيه «1» «2» …
final List<(RegExp, String, int)> _patternCache = [
  for (final e in enPatterns.entries)
    if (e.key.contains('«»'))
      (
        RegExp('^${e.key.split('«»').map(RegExp.escape).join('(.+?)')}\$'),
        e.value,
        // طول النص الثابت في النمط: الأنماط الأكثر تخصيصًا تُقدَّم على العامة.
        e.key.replaceAll('«»', '').length,
      ),
];

/// أرقام الواجهة: عربية-هندية في العربية، ولاتينية في الإنجليزية.
String numText(int n) {
  final s = '$n';
  if (isEnglish) return s;
  const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return s.split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? c : ar[i];
  }).join();
}

String? _fromPattern(String s) {
  (RegExpMatch, String)? best;
  var bestScore = -1;
  for (final (re, en, score) in _patternCache) {
    final m = re.firstMatch(s);
    if (m == null) continue;
    if (score > bestScore) {
      bestScore = score;
      best = (m, en);
    }
  }
  if (best == null) return null;
  final (m, en) = best;
  var out = en;
  for (var i = 1; i <= m.groupCount; i++) {
    out = out.replaceFirst('«$i»', m.group(i) ?? '');
  }
  return out;
}

/// اتجاه نص المحتوى حسب لغته: العربي يُقرأ من اليمين ولو كانت الواجهة إنجليزية.
///
/// يُستخدم لنصوص المخرجات والنشر، لا لعناوين الواجهة: العنوان يتبع لغة الواجهة،
/// والمحتوى يتبع لغته هو.
TextDirection directionOf(String s) {
  for (final r in s.runes) {
    if (r >= 0x0600 && r <= 0x06FF) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) {
      return TextDirection.ltr;
    }
  }
  return TextDirection.ltr;
}

/// النص الثنائي: إنجليزي أولًا ثم عربي.
String bilingual(String ar) => '${tr(ar)}\n$ar';

const Map<String, String> enStrings = {
  'مفاتيح الاحتياط': 'Fallback keys',
  'تُستعمل تلقائيًّا بعد أن يرد مزوّدك بـ429، بلا أي إعداد آخر. اتركها فارغة إن لم تردها.': 'Used automatically after your provider answers 429, with no other setup. Leave them empty if you do not want them.',
  'مفتاح Cloudflare (API token)': 'Cloudflare API token',
  'Account ID (أو الصق العنوان كاملًا)': 'Account ID (or paste the full URL)',
  'مفتاح Z.AI': 'Z.AI key',
  'OVH يعمل بلا مفتاح ولا يحتاج أي شيء منك. اضغط «حفظ» بعد اللصق.': 'OVH works with no key and needs nothing from you. Press Save after pasting.',
  'ناقص مفتاح': 'Key missing',
  'الاحتياط يعمل بعد 429 من مزوّدك، ولا يغيّر إعداداته': 'Fallback runs after a 429 from your provider, and does not change its settings',
  'احتياط': 'Fallback',
  'تغيير نوع المشروع': 'Change the project type',
  'نوع المشروع': 'Project type',
  'تغيير النوع يغيّر معرّف حزمة التطبيق، فيصير البناء تطبيقًا منفصلًا على الهاتف.':
      'Changing the type changes the app package id, so the build becomes a separate app on the phone.',
  'بلا مزوّد · نسخة تجريبية': 'No provider · demo output',
  'بلا مفتاح': 'No key',
  'بلا عنوان': 'No address',
  'بلا موديل': 'No model',
  'المزوّد المخصص محذوف': 'The custom provider was deleted',
  'بلا مزوّد': 'No provider',
  'نزّل الـAPK على الهاتف': 'Download the APK to your phone',
  'افتح الرابط في المتصفح': 'Open the link in the browser',
  'تعذّر تنزيل ملف الـAPK. تحقّق من الاتصال ثم أعد المحاولة.':
      'Could not download the APK. Check the connection and try again.',
  'أُلغي الحفظ.': 'Save cancelled.',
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
  'امسح كل البيانات؟': 'Erase all data?', // l10n:unused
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
  'أعِد الافتراضي': 'Reset to default', // l10n:unused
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
  'شغّل الأقسام الخمسة': 'Run the five departments', // l10n:unused?
  'قيد التشغيل…': 'Running…',
  'ملفات هذا القسم': 'This department’s files',
  'أضف ملفًا': 'Add a file',
  'ورقة الأسلوب': 'Style sheet',
  'ورقة الأسلوب والصورة المرجعية (مشتركة)':
      'Style sheet and reference image (shared)',
  'مراجعة الأقسام (٥ طلبات كحد أقصى)': 'Department review (5 calls max)',
  'المراجعة قيد التشغيل…': 'Review running…',
  'يصلح الكود': 'Fixing the code',
  'بدون ورقة أسلوب أو صورة مرجعية يكون المخرج عامًّا ولا يشبه لعبة محددة. إذا أردت مظهرًا معيّنًا، فارفع صورة أو اكتب وصف الأسلوب.':
      'Without a style sheet or a reference image the output comes out generic and does not look like a specific game. If you want a particular look, upload an image or write the style.',
  'انسخ الرابط': 'Copy the link',
  'انسخ السجل': 'Copy the log',
  'يكتب الكود': 'Writing the code',
  'يبني': 'Building',
  'ما بدأ': 'Not started',
  'رابط الـAPK': 'APK link',
  'وجّهه لقسم البرمجة': 'Point it at the code department',
  'يصبح هذا الموديل مزوّد قسم البرمجة بدل الافتراضي.':
      'This model becomes the code department provider instead of the default.',
  'مجاني بلا بطاقة. حده الأساسي عدد الرموز في الدقيقة.':
      'Free, no card. Its main limit is tokens per minute.',
  'سياق ٦٥ ألف رمز. لا طبقة مجانية دائمة: الوصول التجريبي يشترط وسيلة دفع موثّقة، بخلاف Groq. يناسب قسم البرمجة.':
      '65K-token context. No permanent free tier: trial access requires a verified payment method, unlike Groq. It suits the code department.',

  'يتطلب الوصول التجريبي وسيلة دفع موثّقة.':
      'Trial access requires a verified payment method.',  'dart analyze رفض الكود — أرسلت الأخطاء إلى قسم البرمجة ليصلحها، ثم أعيد البناء.':
      'dart analyze rejected the code — the errors went to the code department to fix, then I rebuild.',
  'لا يوجد مزوّد جاهز لقسم البرمجة، فلا أستطيع إصلاح الأخطاء تلقائيًا.':
      'No provider is ready for the code department, so I cannot fix the errors automatically.',
  'انقطع رد المزوّد ولم يكتمل — بقي الكود السابق كما هو.':
      'The provider reply was cut off and did not complete — the previous code stays as it was.',
  'ملف lib/main.dart رجع فارغًا أو ناقصًا. أعد تشغيل قسم البرمجة.':
      'The lib/main.dart file came back empty or incomplete. Run the code department again.',
  'يقرأ الصور': 'Reads images',
  ' · يقرأ الصور': ' · reads images',
  'فعّله إذا كانت الخدمة تقبل صورًا مع الطلب — مراجعة الجودة تحتاجه لكي تقرأ لقطات البناء.':
      'Turn it on if the service accepts images with the request — the quality review needs it to read the build screenshots.',
  'لا لقطات بعد — ابنِ مرة واحدة، فالمراجعة تكتب من شاشات البناء.':
      'No screenshots yet — build once, and the review writes from the built screens.',
  'بناء APK على GitHub': 'Build the APK on GitHub',
  'ابنِ على GitHub': 'Build on GitHub',
  'يجب أن ينتهي قسم البرمجة أولًا': 'The code department must finish first',
  'رابط APK': 'APK link', // l10n:unused
  'ملفات هذا البناء': 'Files from this build',
  'صور المتجر': 'Store screenshots',
  'انقطع رد المزوّد ولم يكتمل بعد ثلاث محاولات — لم يُخزَّن أي شيء. أعد تشغيل القسم.':
      'The provider\'s reply was cut off and did not complete after three attempts — nothing was stored. Run the department again.',
  'انقطع رد المزوّد ولم يكتمل بعد ثلاث محاولات — بقي المخرج السابق كما هو. أعد المحاولة.':
      'The provider\'s reply was cut off and did not complete after three attempts — the previous output is unchanged. Try again.',
  'تُلتقط تلقائيًا مع كل بناء': 'captured automatically with every build',
  'حزمة الرفع بضغطة': 'One-press upload pack',
  'أجهّز الحزمة…': 'Preparing the pack…',
  'يجمع الحزمة والصور والنصوص في ملف ZIP واحد ويفتح المشاركة. لا يرفع إلى Play بنفسه.':
      'Collects the bundle, the screenshots and the texts into a single ZIP file and opens sharing. It does not upload to Play itself.',
  'كل ملف يُفتح على الهاتف مباشرة.': 'Each file opens on the phone directly.',
  'التطبيق (APK)': 'The app (APK)',
  'حمّل الملف وثبّته على هاتفك': 'Download and install it on the phone',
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
  'حلّل الفشل بالعربية': 'Analyse the failure in Arabic', // l10n:unused?
  'أضفه إلى توجيه قسم البرمجة': 'Add it to the code department’s direction', // l10n:unused
  'التفاصيل من المزوّد': 'Details from the provider',
  'نسخة تجريبية': 'Demo output',
  'بدون مفتاح · نسخة تجريبية': 'No key · demo version',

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
  // ---- الترجمة الكاملة: كل نص ظاهر في الواجهة ----
  'يعمل': 'Works',
  'جزئي': 'Partial',
  'أنت': 'You',
  'تغيّر': 'Changed',
  'فشل': 'Failed',
  'لديه مخرج، ولا يوجد توجيه جديد — يُعاد كما هو': 'Has output and no new direction — reused as is',
  'لا يوجد مزوّد جاهز لقسم الجودة، فلا أستطيع تحليل السجل. ': 'No provider is ready for the quality department, so I cannot analyse the log. ',
  'نجح التشغيل، لكنه لم يُخرج أي ملف APK. افتح التشغيل على GitHub وراجع خطوة البناء.': 'The run succeeded but produced no APK. Open the run on GitHub and check the build step.',
  'وثيقة التصميم ناقصة — ستكتب الجودة خطة إنتاج بلا أساس.': 'The design document is missing — quality would write a production plan with no basis.',
  'مخرج البرمجة ناقص — لا يوجد ما تُفحص جودته.': 'The code output is missing — there is nothing for quality to check.',
  'الاتجاه الفني ناقص — سيخرج نص المتجر بلا وصف بصري.': 'The art direction is missing — the store text would come out with no visual description.',
  'خانة «الفكرة» في البيان المشترك فارغة.': 'The "Idea" slot in the shared manifest is empty.',
  'خانة «الحلقة الأساسية» فارغة — فلا تعرف الجودة ما يفعله اللاعب.': 'The "Core loop" slot is empty — quality cannot tell what the player does.',
  'لا يوجد كود من قسم البرمجة — والبناء يحتاج main.dart أولًا.': 'There is no code from the code department — a build needs main.dart first.',

  'خانة «الحلقة الأساسية» فارغة — فلا تعرف الجودة ما يفعله المستخدم.':
      'The "Core loop" slot is empty — quality cannot tell what the user does.',  'ردٌّ غير مفهوم من GitHub.': 'Unreadable response from GitHub.',
  'تعذّر قراءة شجرة الكوميت.': 'Could not read the commit tree.',
  'تعذّر بناء الشجرة.': 'Could not build the tree.',
  'تعذّر تسجيل الكوميت.': 'Could not record the commit.',
  'التوكن مرفوض (401) — تحقّق من صحته ومن أن صلاحيته لم تنتهِ.': 'Token rejected (401) — check that it is correct and has not expired.',
  'لم أجد المستودع (404) — تحقّق من الاسم والملكية.': 'Repository not found (404) — check the name and the owner.',
  'لم يُرجع قسم البرمجة بلوك ```dart فيه كود main.dart. أعد تشغيله أو اطلب منه كودًا كاملًا.': 'The code department returned no ```dart block containing main.dart. Run it again or ask it for the full code.',
  'موديلات وبيئات 3D': '3D models and environments',
  'مؤثرات وموسيقى': 'Sound effects and music',
  'فن 2D وأيقونات وواجهات': '2D art, icons and interfaces',
  'خطوط، ومنها عربية': 'Fonts, including Arabic',
  'قوالب ومحرّكات': 'Templates and engines',
  'رابط مخصص': 'Custom endpoint',
  'يحتاج مفتاحًا': 'Needs a key',
  'مخصص': 'Custom',
  'مفتاح الخدمة': 'Service key',
  'الطبقة المجانية في Gemini تستخدم محتواك لتحسين منتجات Google. إن لم ترغب في ذلك، يلزم مفتاح مدفوع.': 'The Gemini free tier uses your content to improve Google products. If you would rather not, a paid key is required.',
  'لعبة': 'Game',
  'تطبيق': 'App',
  'أداة': 'Tool',
  'بالانتظار': 'Waiting',
  'قيد التشغيل': 'Running',
  'انتهى': 'Done',
  'متوقّف': 'Stopped',
  'وقف': 'Stop',
  'إعادة بناء كاملة': 'Full rebuild',
  'المفتاح غير صحيح، أو لا يملك صلاحية على هذا الموديل.': 'The key is wrong, or it has no access to this model.',
  'المزوّد يطلب رصيدًا — انتهى الرصيد أو رُفضت البطاقة.': 'The provider wants credit — the balance is empty or the card was declined.',
  'الموديل أو العنوان غير موجود. راجع اسم الموديل.': 'The model or the address does not exist. Check the model name.',
  'الطلب أكبر من المسموح. أزل ملفًا أو اختصر التوجيه.': 'The request is larger than allowed. Remove a file or shorten the direction.',
  'انتهى رصيدك اليومي عند هذا المزوّد، أو أنه يحدّ من عدد الطلبات. أعد المحاولة بعد قليل أو غيّر المزوّد.': 'You have reached today\'s limit at this provider, or it caps requests. Try again shortly or switch provider.',
  'المزوّد حدّ عدد الرموز بالدقيقة ورفض الطلب. أعد المحاولة بعد قليل.': 'The provider hit its per-minute token limit and refused the request. Try again shortly.',
  '١٥ كانون الأول ٢٠٢٦': '15 December 2026',
  'سبب التوقف': 'What stopped',
  'بلا رسالة': 'no message',
  'انبنى الـAPK، والجودة لم تراجعه — البناء ليس دليل جودة.': 'The APK is built and Quality has not reviewed it — a build is not proof of quality.', // l10n:unused
  'انبنى الـAPK، لكن قسم الجودة فشل — فلا مراجعة لهذا البناء.': 'The APK is built, but the Quality department failed — so this build has no review.', // l10n:unused
  'قسم الجودة قيد التشغيل على هذا البناء.': 'The Quality department is running on this build.', // l10n:unused
  'انبنى الـAPK، والجودة كتبت مخرجها بلا جولة مراجعة على هذا البناء.': 'The APK is built and Quality wrote its output without a review round on this build.', // l10n:unused
  'المزوّد رفض الطلب (429) ويقول إن الحصة أو الرصيد انتهى — إعادة المحاولة لا تفيد. راجع رصيدك عنده أو غيّر المزوّد.': 'The provider refused the request (429) and says the quota or balance is used up — retrying will not help. Check your balance there or switch provider.',
  'المزوّد رفض الطلب (429) ولم يذكر أنه حدّ مؤقت، فلم تُعَد المحاولة. راجع حساب المزوّد أو أعد المحاولة بعد قليل.': 'The provider refused the request (429) without saying it is a temporary limit, so it was not retried. Check the provider account or try again later.',
  'خدمة المزوّد متوقفة الآن. أعد المحاولة بعد دقائق.': 'The provider\'s service is down right now. Try again in a few minutes.',
  'لم ينجح الطلب عند المزوّد.': 'The request did not succeed at the provider.',
  'ردٌّ غير مفهوم من المزوّد.': 'Unreadable response from the provider.',
  'أعاد المزوّد ردًّا فارغًا.': 'The provider returned an empty response.',
  'أعاد المزوّد ردًّا فارغًا (قد يكون حظرًا أو حدًّا للاستخدام).': 'The provider returned an empty response (possibly a block or a usage limit).',
  'عمل المفتاح، لكن لم تُسترجع أي موديلات.': 'The key works, but no models came back.',
  'لا يوجد مفتاح.': 'No key.',
  'لا يوجد عنوان للخدمة.': 'No service address.',
  'وثيقة التصميم': 'Design document',
  'هيكل البرمجة': 'Code structure',
  'الاتجاه الفني': 'Art direction',
  'خطة الصوت': 'Sound plan',
  'خطة الإنتاج ونص المتجر': 'Production plan and store text',
  'محتوى مسيء أو غير لائق': 'Offensive or inappropriate content',
  'محتوى خطير أو مؤذٍ': 'Dangerous or harmful content',
  'معلومة خاطئة عني أو عن غيري': 'False information about me or someone else',
  'سبب آخر': 'Another reason',
  'العنوان مطلوب.': 'An address is required.',
  'العنوان غير صالح — اكتبه كاملًا، مثل https://api.example.com/v1': 'Invalid address — write it in full, such as https://api.example.com/v1',
  'أزل اسم المستخدم وكلمة المرور من العنوان.': 'Remove the username and password from the address.',
  'مثال: برج الأرقام': 'Example: Number Tower',
  'اكتب فكرتك بحريتك — جملة أو فقرة.': 'Write your idea freely — a sentence or a paragraph.',
  'أنشئ': 'Create',
  'لا توجد مشاريع بعد. اضغط «مشروع جديد»، واكتب فكرة لعبتك، ودع الأقسام الخمسة تعمل عليها بالترتيب.\n\n': 'No projects yet. Tap "New project", write your game idea, and let the five departments work on it in order.\n\n', // l10n:unused
  'افتح الرابط وحمّل ملف APK الجديد بدل النسخة القديمة.': 'Open the link and install the new APK over the old one.',
  'نسخ الرابط': 'Link copied',
  'كل أصل هنا انقرأ ترخيصه من صفحة مصدره: هل التجاري مسموح، وهل النسب مطلوب. ': 'Every asset here had its licence read from its source page: whether commercial use is allowed, and whether credit is required. ',
  'من يتولى ماذا، وما يفعله الوكيل فعلًا — مبني على العمل الفعلي لا على وعد.': 'Who does what, and what the agent actually does — built on real work, not on a promise.',
  'ما يفعله الوكيل': 'The agent does it',
  'ما لا يفعله': 'What it does not do',
  '١ · تصميم اللعبة': '1 · Game design', // l10n:unused
  'الوكيل': 'The agent',
  'التصميم والاقتصاد والمراحل والحسابات والكتابة.': 'Design, economy, levels, the numbers and the writing.', // l10n:unused
  'الذوق النهائي والقرار في جودة اللعبة.': 'The final taste, and the call on whether the game is good.', // l10n:unused
  '٢ · البرمجة والتطوير': '2 · Code and development',
  'Flutter وKotlin، وهو أكثر الأقسام إثباتًا على مشاريعك.': 'Flutter and Kotlin, the department with the most proof on your projects.',
  'تحدد ما تريد تغييره.': 'You decide what should change.',
  '٣ · الفن والرسومات': '3 · Art and graphics', // l10n:unused
  'أصول CC0 جاهزة من Kenney و KayKit، والواجهات — ممتازة.': 'Ready CC0 assets from Kenney and KayKit, and the interfaces — excellent.',
  'لا يفعله الوكيل': 'Not done by the agent',
  'الرسم من الصفر والأنيميشن المعقّد — ضعيف.': 'Drawing from scratch and complex animation — weak.',
  '٤ · المؤثرات والموتيفات': '4 · Sound effects and motifs', // l10n:unused
  'مؤثرات وموسيقى CC0 من مصادر مجانية.': 'CC0 effects and music from free sources.',
  'موسيقى مخصصة على ذوقك.': 'Custom music to your taste.',
  '٥ · الجودة والإنتاج والتسويق': '5 · Quality, production and marketing',
  'مختبر جودة — أنت': 'QA tester — you',
  'تجرّب اللعبة وتلتقط الأخطاء وتتابع التقرير، ويسندك اختبار آلي وفريق مختبرين.': 'You play the game, catch the bugs and follow the report. Automated tests and a tester pool are behind you.',
  'مدير مشروع ومنتج — الوكيل': 'Project and product manager — the agent',
  'يوزّع العمل على الأقسام، ويتولّى الجدول والميزانية.': 'Splits the work across departments and holds the schedule and the budget.',
  'مسوّق وجلب مستخدمين — أنت': 'Marketing and user acquisition — you',
  'الحملات، الظهور في المتجر، وإيراد الإعلانات والمشتريات.': 'Campaigns, store visibility, and revenue from ads and purchases.',
  'لا يوجد وكيل يجلب تنزيلات، وهذا بالضبط ما أبقى الأعمال السابقة على صفر تنزيل.': 'No agent brings downloads, and that is exactly what kept earlier work at zero downloads.',
  'هذه النسخة': 'This build',
  'تعمل الأقسام الخمسة على مشروعك بالترتيب، وتُخرج وثيقة تصميم، وكود Flutter نصّيًّا، وخطة فن وأصول، وخطة صوت، وخطة إنتاج وفحص ونص متجر.\n\n': 'The five departments work on your project in order and produce a design document, textual Flutter code, an art and assets plan, a sound plan, and a production, QA and store-text plan.\n\n', // l10n:unused
  'افتح استوديو الألعاب': 'Unlock Game Studio',
  'البصمة غير متاحة على هذا الجهاز — استخدم الرمز.': 'Fingerprint is not available on this device — use the PIN.',
  'الرمز غير صحيح.': 'Wrong PIN.',
  'استوديو الألعاب مقفول': 'Game Studio is locked',
  'أدخل الرمز للمتابعة. التحقق على هذا الجهاز وحده.': 'Enter the PIN to continue. Verification happens on this device only.',
  'البصمة': 'Fingerprint',
  'ما اسم التطبيق؟': 'What is the app called?',
  'ما اسم الأداة؟': 'What is the tool called?',
  'لعبة: الأقسام الخمسة تعمل، والفن والصوت جزء من التجربة.': 'Game: all five departments run; art and audio are part of the experience.', // l10n:unused
  'تطبيق: التصميم والبرمجة والجودة. الفن والصوت اختياريان.': 'App: design, code and quality. Art and audio are optional.', // l10n:unused
  'أداة: التصميم والبرمجة والجودة. الفن والصوت اختياريان.': 'Tool: design, code and quality. Art and audio are optional.', // l10n:unused
  'حرفان على الأقل': 'At least two characters',
  'ما الذي يفعله هذا المنتج؟': 'What does this product do?',
  'لعبة قصيرة: جولة، ونقاط، وترقية.': 'A short game: a round, points, an upgrade.',
  'بعد البدء: لكل قسم توجيهه وملفاته، وزر «أعد بناء الكل» يمرّ على الأقسام الخمسة بالترتيب.': 'After you start: each department has its own direction and files, and "Rebuild everything" walks the five departments in order.', // l10n:unused
  'تمّ — ملف APK جاهز.': 'Done — the APK is ready.', // l10n:unused
  'تم بناء ملف APK': 'Built',
  'تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.': 'The APK is built. Download the file and install it on your phone to try it.',
  'تم بناء ملف APK، والجودة لم تراجعه — البناء ليس دليل جودة.': 'The APK is built and Quality has not reviewed it — a build is not proof of quality.',
  'تم بناء ملف APK، لكن قسم الجودة فشل — فلا مراجعة لهذا البناء.': 'The APK is built, but the Quality department failed — so this build has no review.',
  'قسم الجودة قيد التشغيل على هذا الكود.': 'The Quality department is running on this code.',
  'تم بناء ملف APK، والجودة كتبت مخرجها بلا جولة مراجعة على هذا الكود.': 'The APK is built and Quality wrote its output without a review round on this code.',
  'أُضيف التشخيص إلى توجيه قسم البرمجة.': 'The diagnosis was added to the code department\'s direction.',
  'الصوت مكتوم. فعّله من صفحة المفاتيح ← الصوت.': 'Sound is muted. Turn it on in Keys → Sound.',
  'بلّغ عن هذا المخرج': 'Report this output',
  'تفاصيل (اختياري)': 'Details (optional)',
  'يُحفظ البلاغ على هذا الهاتف فقط. ولا يرسله التطبيق إلى أي جهة — فلا يوجد خادم ولا مستقبل للبلاغات. ': 'The report is kept on this phone only. The app sends it nowhere — there is no server and no one to receive it. ', // l10n:unused
  'سجّل البلاغ': 'Save the report',
  'حُفظ البلاغ على هذا الهاتف، ولم يُرسل إلى أي جهة.': 'The report was saved on this phone and sent nowhere.',
  'يلزم توكن ومستودع في «المفاتيح» أولًا.': 'A token and a repository are needed in "Keys" first.',
  'لا يوجد مستودع عمل. أدخل اسم المستودع في «المفاتيح».': 'No work repository. Enter the repository name in "Keys".',
  'كُتب الكوميت. في انتظار ظهور التشغيل…': 'The commit is written. Waiting for the run to appear…',
  'لم يُرجع GitHub أي تشغيل، وردّ بـ403/404 — غالبًا Actions معطّلة على الحساب أو المستودع. افتح Settings → Actions في GitHub وفعّلها.': 'GitHub returned no run, and answered 403/404 — Actions is most likely disabled on the account or the repository. Open Settings → Actions on GitHub and enable it.',
  'سُجّل الكوميت، لكن لم يظهر أي تشغيل خلال ٩٠ ثانية. تأكّد من تفعيل Actions على المستودع، ومن وجود الملف .github/workflows/build-apk.yml على الفرع main.': 'The commit was recorded, but no run appeared within 90 seconds. Check that Actions is enabled on the repository, and that .github/workflows/build-apk.yml exists on the main branch.',
  'نجح البناء، لكني لم أجد ملف APK في الإصدار. افتح التشغيل على GitHub.': 'The build succeeded, but I found no APK in the release. Open the run on GitHub.',
  'ما زال يبني بعد ١٢ دقيقة. افتح التشغيل على GitHub وانظر أين توقّف.': 'Still building after 12 minutes. Open the run on GitHub and see where it is stuck.',
  'قبل قسم الجودة': 'Before the quality department',
  'في نواقص تجعل مخرج الجودة عامًّا:': 'Some gaps will make the quality output generic:',
  'يمكنك المتابعة، لكن اعلم أن الخطة لن تكون قائمة على أساس كامل.': 'You can continue, but the plan will not rest on a full basis.',
  'متابعة': 'Continue',
  'سيتوقّف قبل القسم التالي — والطلب الجاري لا يُلغى.': 'It will stop before the next department — the current request is not cancelled.',
  'احفظ المشروع على GitHub': 'Save the project to GitHub',
  'أعِد من البداية': 'Restart from scratch',
  'سيتوقّف بعد القسم الحالي…': 'Stopping after the current department…',
  'الترتيب ثابت: التصميم ← البرمجة ← الفن ← الصوت ← الجودة. وكل قسم يأخذ مخرجات ما قبله.': 'The order is fixed: design → code → art → sound → quality. Each department takes the output of the one before it.', // l10n:unused
  'تكتب الجودة ملاحظات لكل قسم، ولا يعدّل كل قسم إلا على ملاحظاته هو. وتحت كل جولة: مخرج كل قسم قبل المراجعة وبعدها.': 'Quality writes notes for each department, and each department changes only its own notes. Under each round: every department\'s output before and after.',
  'لم تصلها ملاحظات — لم تُمَسّ': 'Received no notes — left untouched',
  'تُحفظ هنا نسخة من كل إعادة بناء قبل أن تتغيّر — ارجع إلى أي نسخة إذا كانت التي بعدها أفضل.': 'Every rebuild is saved here before it changes — step back to any version if the next one turns out better.',
  'استرجاع': 'Restore',
  'نسخ': 'Copied',
  'قيد الكتابة': 'Writing the code',
  'قيد البناء': 'Building',
  'لا يوجد تشغيل': 'No run',
  'لم يبدأ': 'Not started',
  'نسخ السجل': 'Log copied',
  'ملفات': 'files',
  'تذهب هذه إلى كل قسم يُنتج واجهات أو شكلًا (الفن، البرمجة، الجودة). ': 'These go to every department that produces interfaces or visuals (art, code, quality). ',
  'ألوان، وإحساس، ومراجع بصرية، وحجم الشخصيات…': 'Colours, feel, visual references, character scale…',
  'بدون ورقة أسلوب أو صورة مرجعية يكون المخرج عامًّا ولا يشبه لعبة محددة. ': 'Without a style sheet or a reference image the output is generic and resembles no particular game. ',
  'الجهاز لا يحتوي على محرّك تعرّف كلام مثبّت.': 'This device has no speech recognition engine installed.',
  'وقّف التسجيل': 'Stop recording',
  'تحدّث': 'Speak',
  'خانات ثابتة يقرأها كل قسم ويكتب في خانته وحدها، بدل تبادل نصوص طويلة.': 'Fixed slots that every department reads, writing only its own, instead of passing long texts around.',
  'النشر': 'Publishing',
  '٦ — من مخرجات الأقسام': '6 — from the department outputs',
  'ملخّص عربي، ملخّص إنجليزي، ونص جاهز للنسخ إلى فيسبوك. ': 'An Arabic summary, an English summary, and text ready to copy into Facebook. ',
  'الملخّص بالعربية': 'Summary in Arabic',
  'نص جاهز لفيسبوك': 'Text ready for Facebook',
  'نُسخ نص فيسبوك إلى الحافظة.': 'The Facebook text was copied to the clipboard.',
  'انسخ نص فيسبوك': 'Copy Facebook text',
  'مشاركة': 'Share',
  'لا يوجد مخرج بعد.': 'No output yet.',
  'اختر رمزًا من أربعة أرقام': 'Choose a four-digit PIN',
  'أدخل الرمز الحالي': 'Enter the current PIN',
  'الرمز الحالي غير صحيح.': 'The current PIN is wrong.',
  'أدخل الرمز الحالي لإطفاء القفل': 'Enter the current PIN to turn the lock off',
  'الرمز': 'PIN',
  'أعد الرمز': 'Repeat the PIN',
  'الرمز أربعة أرقام.': 'The PIN is four digits.',
  'الرمزان غير متطابقين.': 'The two PINs do not match.',
  'حفظ': 'Save',
  'اقفل': 'Lock',
  'أدخل التوكن واسم المستودع أولًا (owner/repo).': 'Enter the token and the repository name first (owner/repo).',
  'جارٍ الاختبار…': 'Testing…',
  'استيراد مشروع': 'Import a project',
  'الصق نص المشروع المصدَّر هنا': 'Paste the exported project text here',
  'استورد': 'Import',
  'هذا النص ليس مشروعًا صالحًا. تأكّد من نسخ النص كاملًا.': 'This text is not a valid project. Make sure you copied the whole text.',
  'يلزم توكن ومستودع في بطاقة GitHub أولًا.': 'A token and a repository are needed in the GitHub card first.',
  'جارٍ القراءة من GitHub…': 'Reading from GitHub…',
  'لم أجد مشاريع محفوظة في هذا المستودع.': 'No saved projects found in this repository.',
  'الملفات موجودة، لكن تعذّر عليّ قراءتها كمشاريع.': 'The files are there, but I could not read them as projects.',
  'هل تريد مسح كل البيانات؟': 'Erase all data?',
  'يُمحى كل شيء من هذا الهاتف:\n': 'Everything is erased from this phone:\n',
  'مثال: gpt-4o-mini': 'Example: gpt-4o-mini',
  'الاسم ومعرّف الموديل مطلوبان.': 'The name and the model id are required.',
  'يُدخل مفتاح كل مزوّد هنا، وتبقى المفاتيح على هاتفك داخل مساحة التطبيق، ولا تخرج إلى أي جهة إلا إلى مزوّد الخدمة وقت الطلب.': 'Each provider\'s key is entered here. Keys stay on your phone inside the app\'s storage, and go nowhere except to the service provider at request time.',
  'أي خدمة تتحدث صيغة OpenAI: اسم تختاره أنت، وعنوان، ومفتاح، ومعرّف الموديل. ': 'Any service that speaks the OpenAI format: a name you choose, an address, a key, and a model id. ',
  'لم تُضف أي موديل بعد.': 'No model added yet.',
  'الافتراضي: التصميم ChatGPT، والبرمجة Claude، والفن Gemini، والصوت DeepSeek، والجودة والإنتاج رابط مخصص. غيّرها متى شئت.': 'Default: design ChatGPT, code Claude, art Gemini, sound DeepSeek, quality and production a custom endpoint. Change them whenever you like.',
  'استرجاع الافتراضي': 'Reset to default',
  'موديل': 'Model',
  'التبديل يغيّر عناوين الواجهة والأزرار. تبقى نصوص الأقسام ومطالباتها عربية، لأنها مكتوبة للعربي.': 'The switch changes interface titles and buttons. Department outputs and prompts stay Arabic, because they are written for Arabic.', // l10n:unused
  'بصوت الجهاز العربي. لا يُقرأ الكود — بل ملخّص قصير، ويُذكر أنه ملخّص.': 'In the device\'s Arabic voice. Code is not read aloud — a short summary is, and it says it is a summary.',
  'يوقف القراءة فورًا، ويكتم أي صوت لاحق.': 'Stops reading immediately and mutes any later sound.',
  'لا توجد موسيقى في هذه النسخة، فلا يوجد خيار لتشغيلها. لم أضف زرًّا بلا وظيفة.': 'There is no music in this build, so there is no switch for it. I did not add a control with no function.',
  'قفل التطبيق': 'App lock',
  'قفل عند الفتح': 'Lock at launch',
  'رمز من أربعة أرقام، وبصمة إن وُجدت. لا حساب ولا خادم — كل شيء على هذا الجهاز.': 'A four-digit PIN, and a fingerprint where available. No account and no server — everything on this device.',
  'البصمة أيضًا': 'Fingerprint too',
  'إذا كان الهاتف يحتوي على بصمة مسجّلة.': 'If the phone has a fingerprint enrolled.',
  'تغيير الرمز': 'Change the PIN',
  'يُمحى كل شيء من هذا الهاتف — لا توجد نسخة عندنا.': 'Everything is erased from this phone — we keep no copy.',
  'مفتاح التوقيع': 'Signing key',
  'كل نسخة من هذا التطبيق تُوقَّع بمفتاح واحد اسمه مفتاح التوقيع. ': 'Every build of this app is signed with one key, called the signing key. ',
  'سياسة الخصوصية': 'Privacy policy',
  'بالعربية والإنجليزية — تفتح في المتصفح.': 'In Arabic and English — opens in the browser.',
  'Cairo — OFL 1.1 (خط الواجهة المضمّن) · Flutter · MIT (Flame) · Apache 2.0 لأيقونات Material — كل واحد مذكور بترخيصه بمكتبة الأصول.': 'Cairo — OFL 1.1 (the bundled interface font) · Flutter · MIT (Flame) · Apache 2.0 for the Material icons — each one listed with its licence in the asset library.',
  'الموديل': 'Model',
  'اسم الموديل': 'Model name',
  'سقف اليوم': 'Daily cap',
  'مثال 50': 'Example: 50',
  'العنوان (OpenAI-compatible)': 'Address (OpenAI-compatible)',
  'هذه الخانة لأي خدمة تتحدث صيغة OpenAI نفسها: اسم تختاره أنت، وعنوان، ومفتاح، ومعرّف الموديل. وإذا لم يتوفر لديك مزوّد، يعمل القسم بنسخة تجريبية.': 'This field is for any service that speaks the OpenAI format: a name you choose, an address, a key, and a model id. If you have no provider, the department runs on demo output.',
  'GitHub — بناء APK': 'GitHub — building the APK',
  'التوكن يفتح للمطبيق مستودعين: مستودع الكود العام، ومستودع أعمالك الخاص. ': 'The token gives the app two repositories: the public code repository, and your private work repository. ',
  'التوكن (PAT)': 'Token (PAT)',
  'اتركه فارغًا ليُشتق تلقائيًا: owner/repo-work': 'Leave it empty and it is derived automatically: owner/repo-work',
  'مشاريعك وألعابك تُكتب هنا فقط، وهذا المستودع خاص دائماً. ': 'Your projects and games are written here only, and this repository is always private. ', // l10n:unused
  'مستودع خاص': 'Private repository',
  'العام: دقائق Actions مجانية بلا حد. والخاص: تُخصم من رصيد حسابك الشهري (١٢ دولارًا على الخطة المجانية).': 'Public: Actions minutes are free with no limit. Private: minutes are charged against your monthly allowance (\$12 on the free plan).',
  'لا توجد مشاريع بعد': 'No projects yet',
  'يقرأ المشاريع المحفوظة في مستودعك ويسترجعها إلى هاتفك': 'Reads the projects saved in your repository and restores them to your phone',
  'الجهاز لا يحتوي على صوت عربي مثبّت. ثبّت صوتًا عربيًّا من إعدادات النظام، ': 'The device has no Arabic voice installed. Install an Arabic voice in the system settings, ',
  '، ': ', ',
  'هذا الجواب كود، فسأقول ملخّصًا صوتيًّا بدل قراءته كاملًا. ': 'This answer is code, so I will give a short spoken summary instead of reading it all. ',
  'افتح النص وراجعه.': 'Open the text and review it.',
  'رابط': 'link',
  '١': '1',
  'تصميم اللعبة': 'Game design',
  'التصميم والاقتصاد والمراحل والحسابات. والذوق النهائي لك.': 'Design, economy, levels and the numbers. The final taste is yours.',
  'اكتب وثيقة تصميم اللعبة لهذا المشروع.': 'Write the game design document for this project.',
  '٢': '2',
  'البرمجة والتطوير': 'Code and development',
  'اكتب هيكل مشروع Flutter وكود main.dart لهذا المشروع.': 'Write the Flutter project structure and the main.dart code for this project.',
  '٣': '3',
  'الفن والرسومات': 'Art and graphics',
  'أصول CC0 جاهزة من Kenney و KayKit قوية، والواجهات ممتازة. الرسم من الصفر والأنيميشن المعقّد ضعيف.': 'Ready CC0 assets from Kenney and KayKit are strong, and the interfaces are excellent. Drawing from scratch and complex animation are weak.',
  'اكتب الاتجاه الفني وقائمة الأصول واللقطات لهذا المشروع.': 'Write the art direction, the asset list and the store screenshots for this project.',
  '٤': '4',
  'المؤثرات والموتيفات': 'Sound effects and motifs',
  'مؤثرات وموسيقى CC0 من مصادر مجانية، وهي غير مخصصة لذوقك.': 'CC0 effects and music from free sources; they are not tailored to your taste.',
  'اكتب خطة الصوت والمؤثرات لهذا المشروع.': 'Write the sound and effects plan for this project.',
  '٥': '5',
  'الجودة والإنتاج والتسويق': 'Quality, production and marketing',
  'إدارة المشروع والجدول والاختبار الآلي عند الوكيل. أما التجربة النهائية والحملات وجلب التنزيلات فعندك.': 'Project management, the schedule and automated testing sit with the agent. The final experience, the campaigns and bringing downloads sit with you.',
  'اكتب خطة الإنتاج وفحص الجودة ونص المتجر لهذا المشروع.': 'Write the production plan, the quality check and the store text for this project.',
  'الحلقة الأساسية': 'Core loop',
  'التحكم': 'Controls',
  'قرارات تقنية': 'Technical decisions',
  'الاتجاه البصري': 'Visual direction',
  'الألوان': 'Colours',
  'الأصول': 'Assets',
  'الشاشات': 'Screens',
  'المخاطر': 'Risks',
  'نص أو مستند تصميم': 'Design text or a document',
  'ملفات كود، مشروع مضغوط، أو مقتطف': 'Code files, a zipped project, or a snippet',
  'صور مرجعية': 'Reference images',
  'ملفات صوت': 'Audio files',
  'لقطات شاشة أو ملاحظات': 'Screenshots or notes',
  'ورقة الأسلوب والصورة المرجعية': 'Style sheet and reference image',
  'KayKit — حزم شخصيات وبيئات': 'KayKit — character and environment packs',
  'الصفحة تقول بالحرف: مجاني للاستخدام الشخصي والتجاري، بلا نسب، CC0. صيغ FBX و GLTF.': 'The page says in as many words: free for personal and commercial use, no credit, CC0. FBX and GLTF formats.',
  'Kenney — أصول 3D': 'Kenney — 3D assets',
  'صفحة الدعم: كل أصول kenney.nl ملك عام CC0، والنسب غير مطلوب.': 'The support page: all kenney.nl assets are public domain CC0, and credit is not required.',
  'Kenney UI Pack (٤٣٠ أصلاً)': 'Kenney UI Pack (430 assets)',
  'أزرار ولوحات وشرائح جاهزة؛ صفحة الأصل مكتوب عليها CC0 License.': 'Ready buttons, panels and sliders; the asset page carries CC0 License.',
  'آلاف الأيقونات؛ النسب مطلوب بصيغة «Icons made by …».': 'Thousands of icons; credit is required in the form "Icons made by …".',
  'أيقونات خطية نظيفة؛ ISC يتطلّب إبقاء نص الترخيص.': 'Clean line icons; the ISC licence asks for the licence text to be kept.',
  'مدمجة أصلاً في Flutter؛ الترخيص Apache 2.0.': 'Built into Flutter already; licensed Apache 2.0.',
  'Kenney — مؤثرات صوتية': 'Kenney — sound effects',
  'مؤثرات قصيرة جاهزة؛ نفس سياسة الموقع CC0.': 'Ready short effects; the same CC0 policy as the site.',
  'OpenGameArt — مجموعة CC0': 'OpenGameArt — CC0 collection',
  'CC0 (لكل أصل رخصته)': 'CC0 (each asset has its own licence)',
  'الترخيص لكل أصل على صفحته — يجب التأكد منه قبل الاستخدام؛ وهناك أصناف CC-BY كذلك.': 'Each asset\'s licence sits on its page — check it before use; some are CC-BY.',
  'Freesound — أصوات CC0': 'Freesound — CC0 sounds',
  'CC0 (مع فلتر CC-BY)': 'CC0 (with a CC-BY filter)',
  'فلتر الرخصة موجود بالبحث؛ CC0 بلا نسب، CC-BY بنسب.': 'The licence filter is in the search; CC0 needs no credit, CC-BY does.',
  'خط عربي حديث بلا حواف زخرفية (sans-serif)، مناسب للواجهات والأرقام.': 'A modern Arabic typeface without serifs (sans-serif), suited to interfaces and numerals.',
  'خط عربي هندسي واضح، أوزانه متعددة.': 'A clear geometric Arabic typeface with several weights.',
  'نسخ تقليدي، مناسب للنصوص الطويلة.': 'A traditional naskh, suited to long texts.',
  'محرّك ألعاب 2D لـFlutter؛ MIT يتطلّب إبقاء نص الترخيص.': 'A 2D game engine for Flutter; MIT asks for the licence text to be kept.',
  'بناء ٢٤ · ١٤ كانون الأول ٢٠٢٦': 'Build 24 · 14 December 2026', // l10n:unused
  'استخدام تجاري مسموح': 'commercial use allowed',
  'تجاري ممنوع': 'commercial use not allowed',
  'نسب المؤلف مطلوب': 'credit required',
  'بلا نسب': 'no credit needed',
  'بدون نتيجة': 'no result',
  ' · ناقص مفتاح أو عنوان': ' · missing key or address',
  'يكتب': 'Writes',
  'والتوجيه:': 'direction:',
  'بيعيد على مخرجاته بموجب توجيهك:': 'Redraws its output under your direction:',
  'أدخل مفتاحًا ورابطًا لقسم الجودة ثم أعد المحاولة.': 'Add a key and an address for the quality department, then try again.',
  'لا يوجد مزوّد جاهز لقسم الجودة، فلا أستطيع تحليل السجل. أدخل مفتاحًا ورابطًا لقسم الجودة ثم أعد المحاولة.': 'No provider is ready for the quality department, so I cannot analyse the log. Add a key and an address for the quality department, then try again.',
  'غيّره إلى خاص أو احذفه، فينشئ التطبيق واحدًا خاصًّا.': 'Make it private or delete it, and the app creates a private one.',
  'ولا يُرسل المفتاح على اتصال غير مشفّر.': 'and the key is not sent over an unencrypted connection.',
  'بلا مفاتيح: يُعيد كل قسم نسخة تجريبية محلية لرؤية الشكل، مكتوبًا عليها «بلا مفتاح».': 'With no keys, every department returns a local demo copy so you can see the shape, marked "No key".',
  'لا توجد مشاريع بعد. اضغط «مشروع جديد»، واكتب فكرة لعبتك، ودع الأقسام الخمسة تعمل عليها بالترتيب.\n\nبلا مفاتيح: يُعيد كل قسم نسخة تجريبية محلية لرؤية الشكل، مكتوب عليها «بلا مفتاح».': 'No projects yet. Tap "New project", write your game idea, and let the five departments work on it in order.\n\nWith no keys, every department returns a local demo copy so you can see the shape, marked "No key".', // l10n:unused
  'أي أصل لم يُقرأ ترخيصه لا يُدرَج في المكتبة — النقص أهون من الخطأ. ': 'Any asset whose licence has not been read is left out of the library — a gap is better than a mistake.',
  'تطّلع أقسام الفن والصوت على هذه اللائحة وتسمّي منها أصولًا حقيقية.': 'The art and sound departments read this list and name real assets from it.',
  'كل أصل هنا انقرأ ترخيصه من صفحة مصدره: هل التجاري مسموح، وهل النسب مطلوب. أي أصل لم يُقرأ ترخيصه لا يُدرَج في المكتبة — النقص أهون من الخطأ. تطّلع أقسام الفن والصوت على هذه اللائحة وتسمّي منها أصولًا حقيقية.': 'Every asset here had its licence read from its source page: whether commercial use is allowed, and whether credit is required. Any asset whose licence has not been read is left out of the library — a gap is better than a mistake. The art and sound departments read this list and name real assets from it.',
  'بناء الـAPK يتم على GitHub Actions: تُدخل توكنًا ومستودعًا في «المفاتيح»، ويكتب التطبيق كود اللعبة هناك ثم يعيد رابط التنزيل. ': 'The APK is built on GitHub Actions: you enter a token and a repository in "Keys", the app writes the game code there, then returns the download link.', // l10n:unused
  'البناء نفسه على GitHub، لا على الهاتف.\n\n': 'The build itself runs on GitHub, not on the phone.\n\n',
  'تبقى المفاتيح على هاتفك. وإذا كان قسم بدون مفتاح، يعيد نسخة تجريبية محلية مكتوبًا عليها «بلا مفتاح» لرؤية الشكل فقط.': 'Keys stay on your phone. If a department has no key, it returns a local demo copy marked "No key", only so you can see the shape.',
  'تعمل الأقسام الخمسة على مشروعك بالترتيب، وتُخرج وثيقة تصميم، وكود Flutter نصّيًّا، وخطة فن وأصول، وخطة صوت، وخطة إنتاج وفحص ونص متجر.\n\nبناء APK يتم على GitHub Actions: تُدخل توكنًا ومستودعًا في «المفاتيح»، ويكتب التطبيق كود اللعبة هناك ثم يعيد رابط التنزيل. البناء نفسه على GitHub، لا على الهاتف.\n\nتبقى المفاتيح على هاتفك. وإذا كان قسم بدون مفتاح، يعيد نسخة تجريبية محلية مكتوب عليها «بلا مفتاح» لرؤية الشكل فقط.': 'The five departments work on your project in order and produce a design document, textual Flutter code, an art and assets plan, a sound plan, and a production, QA and store-text plan.\n\nThe APK is built on GitHub Actions: you enter a token and a repository in "Keys", the app writes the game code there, then returns the download link. The build itself runs on GitHub, not on the phone.\n\nKeys stay on your phone. If a department has no key, it returns a local demo copy marked "No key", only so you can see the shape.', // l10n:unused
  'لو المخرج نفسه غير لائق، امسحه من نفس المشروع.': 'If the output itself is inappropriate, delete it from the same project.', // l10n:unused
  'يُحفظ البلاغ على هذا الهاتف فقط، ولا يرسله التطبيق إلى أي جهة — فلا يوجد خادم ولا جهة تستقبله. وإذا كان المخرج نفسه غير لائق، فامسحه من المشروع نفسه.': 'The report is kept on this phone only. The app sends it nowhere — there is no server and no one to receive it. If the output itself is inappropriate, delete it from the same project.',
  'ولا يراها أي قسم آخر.': 'No other department sees them.',
  'تذهب هذه إلى كل قسم يُنتج واجهات أو شكلًا (الفن، البرمجة، الجودة). ولا يراها أي قسم آخر.': 'These go to every department that produces interfaces or visuals (art, code, quality). No other department sees them.',
  'إذا أردت مظهرًا معيّنًا، فارفع صورة أو اكتب وصف الأسلوب.': 'If you want a particular look, upload an image or write the style.',
  'بدون ورقة أسلوب أو صورة مرجعية يكون المخرج عامًّا ولا يشبه لعبة محددة. إذا أردت مظهرًا معيّنًا، ارفع صورة أو اكتب وصف الأسلوب.': 'Without a style sheet or a reference image the output is generic and resembles no particular game. If you want a particular look, upload an image or write the style.', // l10n:unused
  'التطبيق لا ينشر تلقائيًا ولا يقرأ التعليقات — أنت من ينشر.': 'The app does not publish on its own and does not read comments — you publish.',
  'ملخّص بلغة المشروع، ونص جاهز للنسخ إلى فيسبوك. التطبيق لا ينشر تلقائيًا ولا يقرأ التعليقات — أنت من ينشر.': 'A summary in the project language, and text ready to paste into Facebook. The app does not publish on its own and does not read comments — you publish.',
  'الملخّص': 'Summary',
  'ملخّص عربي، ملخّص إنجليزي، ونص جاهز للنسخ إلى فيسبوك. التطبيق لا ينشر تلقائيًا ولا يقرأ التعليقات — أنت من ينشر.': 'An Arabic summary, an English summary, and text ready to copy into Facebook. The app does not publish on its own and does not read comments — you publish.',
  'أنشئه مرة واحدة من المتصفح (فارغًا، ومع README)، ثم ارجع إلى هنا.': 'Create it once from the browser (empty, with a README), then come back here.',
  '• كل المشاريع ومخرجاتها ونسخها\n': '• Every project, its outputs and its versions\n',
  '• توجيهاتك وملفاتك المرفوعة\n': '• Your directions and uploaded files\n',
  '• مفاتيح المزوّدين وإعداداتها\n': '• Provider keys and their settings\n',
  '• سجل الاستخدام اليومي\n\n': '• The daily usage log\n\n',
  'لا توجد نسخة احتياطية عندنا، ولا يُستعاد شيء بعد المسح.': 'We hold no backup, and nothing can be restored after erasing.',
  'يُمحى كل شيء من هذا الهاتف:\n• كل المشاريع ومخرجاتها ونسخها\n• توجيهاتك وملفاتك المرفوعة\n• مفاتيح المزوّدين وإعداداتها\n• سجل الاستخدام اليومي\n\nلا توجد نسخة احتياطية عندنا، ولا يُستعاد شيء بعد المسح.': 'Everything is erased from this phone:\n• Every project, its outputs and its versions\n• Your directions and uploaded files\n• Provider keys and their settings\n• The daily usage log\n\nWe hold no backup, and nothing can be restored after erasing.',
  'من هنا يصبح القسم الخامس حقيقيًا، ويدخل أي مزوّد جديد دون تحديث التطبيق.': 'This makes the fifth department real, and brings in any new provider without updating the app.',
  'أي خدمة تتحدث صيغة OpenAI: اسم تختاره أنت، وعنوان، ومفتاح، ومعرّف الموديل. من هنا يصبح القسم الخامس حقيقيًا، ويدخل أي مزوّد جديد دون تحديث التطبيق.': 'Any service that speaks the OpenAI format: a name you choose, an address, a key, and a model id. This makes the fifth department real, and brings in any new provider without updating the app.',
  'المفتاح محفوظ في مستودع العمل الخاص بك، وكلمة سرّه في أسرار GitHub لا في أي ملف. ': 'The key is kept in your private work repository, and its password in GitHub secrets, not in any file.',
  'لو ضاع المفتاح أو كلمة سرّه: يرفض أندرويد تثبيت أي تحديث فوق النسخة المثبتة، ': 'If the key or its password is lost, Android refuses to install any update over the installed version,', // l10n:unused
  'ويرفض Google Play أي رفع جديد — النسخة القديمة تبقى كما هي إلى الأبد. ': 'and Google Play refuses any new upload — the old version stays as it is for good.', // l10n:unused
  'الحل: لا تحذف مستودع العمل، ولا تحذف أسرار GitHub، واحتفظ بصلاحية الدخول إلى حسابك. ': 'The answer: do not delete the work repository, do not delete the GitHub secrets, and keep access to your account.',
  'وإذا نُشر التطبيق على جوجل بلاي مع «توقيع التطبيق من جوجل»، فجوجل تحتفظ بمفتاح التطبيق الأصلي ': 'If the app is published on Google Play with Play App Signing, Google keeps the original app key', // l10n:unused
  'والمفتاح عندك يصير مفتاح رفع فقط، وساعتها يمكن إعادة ضبطه من Play Console لو ضاع.': 'and your key becomes an upload key only, which can then be reset from Play Console if it is lost.', // l10n:unused
  'كل نسخة من هذا التطبيق تُوقَّع بمفتاح واحد اسمه مفتاح التوقيع. المفتاح محفوظ في مستودع العمل الخاص بك، وكلمة سرّه في أسرار GitHub لا في أي ملف. إذا ضاع المفتاح أو كلمة سرّه، رفض أندرويد تثبيت أي تحديث فوق النسخة المثبتة، ورفض Google Play أي رفع جديد — وتبقى النسخة القديمة كما هي إلى الأبد. والحل: لا تحذف مستودع العمل، ولا تحذف أسرار GitHub، واحتفظ بصلاحية الدخول إلى حسابك. وإذا نُشر التطبيق على Google Play مع «توقيع التطبيق من Google»، فتحتفظ Google بمفتاح التطبيق الأصلي، ويصبح مفتاحك مفتاح رفع فقط، ويمكن عندها إعادة ضبطه من Play Console إذا ضاع.': 'Every build of this app is signed with one key, called the signing key. The key is kept in your private work repository, and its password in GitHub secrets, never in a file. If the key or its password is lost, Android refuses to install any update over the installed version, and Google Play refuses any new upload — the old version stays as it is for good. What to do: do not delete the work repository, do not delete the GitHub secrets, and keep access to your account. If the app is published on Google Play with Play App Signing, Google keeps the original app signing key, and your key becomes an upload key only, which can then be reset from Play Console if it is lost.',
  'أعطه أضيق صلاحية تكفي: Contents و Actions و Workflows على المستودعين.': 'Give it the narrowest scope that works: Contents, Actions and Workflows on both repositories.',
  'التوكن يفتح للمطبيق مستودعين: مستودع الكود العام، ومستودع أعمالك الخاص. أعطه أضيق صلاحية تكفي: Contents و Actions و Workflows على المستودعين.': 'The token gives the app two repositories: the public code repository, and your private work repository. Give it the narrowest scope that works: Contents, Actions and Workflows on both repositories.',
  'إذا لم يستطع التطبيق إنشاءه، يتوقف ويوضح السبب، ولا يكتب شيئًا في المستودع العام.': 'If the app cannot create it, it stops and explains why, and writes nothing into the public repository.',
  'وإلا خرجت القراءة بصوت إنجليزي يقرأ العربية خطأً.': 'otherwise the reading comes out in an English voice that mispronounces Arabic.',
  'الجهاز لا يحتوي على صوت عربي مثبّت. ثبّت صوتًا عربيًّا من إعدادات النظام، وإلا خرجت القراءة بصوت إنجليزي يقرأ العربية خطأً.': 'The device has no Arabic voice installed. Install an Arabic voice in the system settings, otherwise the reading comes out in an English voice that mispronounces Arabic.',
  // مركز التشغيل
  'مركز التشغيل': 'Run Center',
  'الفكرة الحالية': 'Current idea',
  'شغّل الكل': 'Run everything',
  'النتيجة': 'Result',
  'تحميل ملف APK': 'Download the APK',
  'الملف جاهز': 'file ready',
  'بلا ملف APK': 'no APK file',
  'الذهاب إلى مركز التشغيل لمعاينة النتيجة والتحميل': 'Go to Run Center to view the result and download',
  'التشغيل جارٍ — تفاصيل الأقسام تنفتح بعد أن ينتهي.': 'A run is in progress — department details open once it finishes.',
  'هذا ملف بناء سابق — جودة هذا الملف غير مؤكدة، والكود الحالي قد يكون تغيّر بعده.': 'This artifact comes from an earlier build — its quality is unconfirmed, and the current code may have changed since.',
  'لم يُبنَ بعد — شغّل الكل ليظهر رابط الـAPK.': 'Not built yet — run everything to get the APK link.',
  'بانتظار الإعداد': 'Needs setup',
  'هذا النوع يشغّل التصميم والبرمجة والجودة فقط؛ الفن والصوت عند الطلب.': 'This type runs design, code and quality only; art and audio run on demand.',
  'الترتيب ثابت: التصميم ← البرمجة ← الفن ← الصوت ← الجودة، ثم يُبنى الـAPK.': 'The order is fixed: design, then code, then art, then audio, then quality, and then the APK is built.',
  'لا يوجد مشروع بعد — أنشئ مشروعًا أولًا.': 'No project yet — create one first.',
  'لا يوجد توكن أو مستودع — أدخلهما في «المفاتيح» ليُبنى الـAPK.': 'No token or repository — enter both in Keys so the APK can be built.',
  'تسري فورًا: بمجرد اختيار اللغة تتبدّل الواجهة ويُحفظ الاختيار بلا زر حفظ. تبقى نصوص الأقسام ومطالباتها عربية، لأنها مكتوبة للعربي.': 'Applies at once: picking a language switches the interface and saves the choice without pressing save. Department texts and prompts stay Arabic, because they are written for Arabic.',
  'افتح المفاتيح': 'Open Keys',
  'الأقسام الخمسة انتهت — الذي فشل هو بناء الـAPK، لا تشغيل الأقسام.': 'The five departments finished — what failed is the APK build, not the departments.',


  // نوع المشروع: أسماء الأقسام ومطالباتها لكل نوع، ونصوص الشاشة التي تتغيّر معه.
  'التصميم': 'Design',
  'ما يُبنى، ولمن، وبأي خطوات — ولكل نوع كلامه. والذوق النهائي لك.': 'What gets built, for whom, and in what steps — each type in its own terms. Final taste is yours.',
  'اكتب وثيقة التصميم لهذا المشروع.': 'Write the design document for this project.',
  'اكتب هيكل مشروع Flutter وكود هذا المشروع.': 'Write the Flutter project structure and the code for this project.',
  'الشكل والهوية': 'Look and identity',
  'اكتب الشكل والهوية واللقطات لهذا المشروع.': 'Write the look, identity and store shots for this project.',
  'اكتب خطة الصوت لهذا المشروع.': 'Write the sound plan for this project.',
  'ورقة الشكل والصور المرجعية': 'Look sheet and reference images',
  'هوية الواجهة': 'Interface identity',
  'شكل الواجهة': 'Interface look',
  'اللعبة': 'Game',
  'شغّل أقسام اللعبة': 'Run the game departments',
  'التطبيق': 'App',
  'شغّل أقسام التطبيق': 'Run the app departments',
  'هوية الواجهة والشاشات المرجعية (مشتركة)': 'Interface identity and reference screens (shared)',
  'تذهب هذه إلى كل قسم يُنتج واجهات أو شكلًا (الهوية البصرية، البرمجة، الجودة). ولا يراها أي قسم آخر.': 'This goes to every department that produces screens or visuals (visual identity, code, quality). No other department sees it.',
  'ألوان، وخط، وأسلوب الشاشات، وشاشات من تطبيقات تعجبك…': 'Colours, a typeface, the style of the screens, screens from apps you like…',
  'بدون هوية أو شاشة مرجعية يخرج الشكل افتراضيًّا ولا يشبه تطبيقًا معيّنًا. ارفع صورة أو اكتب الهوية.': 'Without an identity or a reference screen the look comes out generic and resembles no particular app. Upload an image or write the identity.',
  'تصميم التطبيق': 'App design',
  'الشاشات وتدفّق المستخدم ووظيفة كل شاشة. والذوق النهائي لك.': 'Screens, the user flow and what each screen does. Final taste is yours.',
  'اكتب وثيقة تصميم التطبيق: الشاشات وتدفّق المستخدم ووظيفة كل شاشة.': 'Write the app design document: screens, the user flow and what each screen does.',
  'Flutter، شاشات وربط بيانات، وهو أكثر الأقسام إثباتًا على مشاريعك.': 'Flutter, screens and data binding — the most proven department on your projects.',
  'اكتب هيكل مشروع Flutter وكود شاشات هذا التطبيق.': 'Write the Flutter project structure and this app\'s screens.',
  'الهوية البصرية والواجهة': 'Visual identity and interface',
  'أيقونة التطبيق، والألوان والخطوط، ولقطات المتجر. الأصول الجاهزة قوية، والرسم من الصفر ضعيف.': 'App icon, colours and typefaces, and store screenshots. Ready assets are strong; drawing from scratch is weak.',
  'اكتب هوية الواجهة وأيقونة التطبيق ولقطات المتجر.': 'Write the interface identity, the app icon and the store screenshots.',
  'الصوت واللمس': 'Sound and haptics',
  'أصوات قصيرة اختيارية واهتزاز. غير مطلوبة في أكثر التطبيقات، وتُترك لذوقك.': 'Optional short sounds and haptics. Most apps do not need them; the call is yours.',
  'اكتب هل يحتاج هذا التطبيق صوتًا، وأي صوت، وأين الاهتزاز.': 'Write whether this app needs sound, which sound, and where the haptics go.',
  'خطة الإصدار وفحص الجودة ونص المتجر. أما التجربة النهائية وجلب التنزيلات فعندك.': 'Release plan, quality check and store text. The final try-out and the downloads are yours.',
  'اكتب خطة الإنتاج وفحص الجودة ونص المتجر لهذا التطبيق.': 'Write the production plan, the quality check and the store text for this app.',
  'الأداة': 'Tool',
  'شغّل أقسام الأداة': 'Run the tool departments',
  'شكل الواجهة (اختياري)': 'Interface look (optional)',
  'اختيارية بالكامل. تذهب إلى الواجهة والبرمجة والجودة، وتُترك فارغة إن أردت واجهة عملية بلا تخصيص.': 'Entirely optional. It goes to the interface, code and quality departments; leave it empty if you want a plain working interface.',
  'ألوان وخط بسيط… أو اتركها فارغة فتخرج الواجهة عملية افتراضية': 'Colours and a simple typeface… or leave it empty and the interface comes out plain and practical',
  'الأداة لا تحتاج ورقة أسلوب: اتركها فارغة فتخرج واجهة عملية واضحة بلا تخصيص. هذه ليست نقيصة.': 'A tool does not need a style sheet: leave it empty and you get a clear, practical interface with no decoration. That is not a shortcoming.',
  'تصميم الأداة': 'Tool design',
  'المهمة الواحدة، وخطواتها، والمدخلات والمخرجات، وحدود الدقة. والذوق النهائي لك.': 'The single job, its steps, inputs and outputs, and the limits of accuracy. Final taste is yours.',
  'اكتب وثيقة تصميم الأداة: المهمة، وخطواتها، والمدخلات والمخرجات.': 'Write the tool design document: the job, its steps, inputs and outputs.',
  'Flutter، شاشة واحدة ومهمة واحدة، وأقل احتمال للخطأ.': 'Flutter, one screen and one job, with the least room for error.',
  'اكتب هيكل مشروع Flutter وكود هذه الأداة.': 'Write the Flutter project structure and the code for this tool.',
  'الواجهة والأيقونة': 'Interface and icon',
  'شكل عملي وأيقونة واضحة. لا حاجة لأسلوب فني ولا أصول مرسومة.': 'A practical look and a clear icon. No art direction and no drawn assets needed.',
  'اكتب شكل الواجهة العملية وأيقونة الأداة.': 'Write the practical interface look and the tool icon.',
  'الصوت (اختياري)': 'Sound (optional)',
  'أداة صامتة افتراضيًا. صوت واحد عند الخطأ أو النجاح إن احتاجت.': 'Silent by default. One sound on error or success if it needs one.',
  'اكتب هل تحتاج هذه الأداة صوتًا، وإن احتاجت فأي صوت واحد.': 'Write whether this tool needs sound, and if so which single sound.',
  'فحص الدقة وخطة الإصدار ونص المتجر. أما التجربة النهائية وجلب التنزيلات فعندك.': 'Accuracy check, release plan and store text. The final try-out and the downloads are yours.',
  'اكتب فحص الدقة وخطة الإنتاج ونص المتجر لهذه الأداة.': 'Write the accuracy check, the production plan and the store text for this tool.',
  'لعبة: الأقسام الخمسة تعمل، وكل قسم يُسأل عن اللعب والفن والصوت.': 'Game: the five departments run, and each is asked about play, art and sound.',
  'تطبيق: الأقسام الخمسة تعمل، وكل قسم يُسأل عن الشاشات والوظيفة لا عن اللعب.': 'App: the five departments run, and each is asked about screens and function, not about play.',
  'أداة: الأقسام الخمسة تعمل، وكل قسم يُسأل عن المهمة الواحدة والدقة لا عن اللعب.': 'Tool: the five departments run, and each is asked about the single job and accuracy, not about play.',
  'ما الذي يفعله التطبيق لمن يستخدمه؟ والباقي على الأقسام.': 'What does the app do for the person using it? The departments handle the rest.',
  'أي مهمة تنجزها الأداة، وما مدخلاتها ومخرجاتها؟ والباقي على الأقسام.': 'Which job does the tool finish, and what goes in and out? The departments handle the rest.',
  'تطبيق يحفظ مصاريف الشهر ويعرض مجموعها.': 'An app that records the month\'s expenses and shows the total.',
  'أداة تحوّل الأرقام العربية إلى لاتينية بضغطة.': 'A tool that turns Arabic numerals into Latin ones in one tap.',
  'بعد البدء: لكل قسم توجيهه وملفاته، وزر «أعد بناء الكل» يمرّ على الأقسام الخمسة بالترتيب — وكل قسم يُسأل بكلام نوع المشروع.': 'After you start: each department has its own direction and files, and «Rebuild all» goes through the five in order — each asked in the words of the project type.',
  '١ · التصميم': '1 · Design',
  'التصميم والكتابة والتخطيط — ولكل نوع كلامه: لعبة أو تطبيق أو أداة.': 'Design, writing and planning — each type in its own terms: game, app or tool.',
  'الذوق النهائي والقرار في جودة المشروع.': 'Final taste and the call on the project\'s quality.',
  '٣ · الشكل والهوية': '3 · Look and identity',
  '٤ · الصوت': '4 · Sound',
  'لا توجد مشاريع بعد. اضغط «مشروع جديد»، واكتب فكرة مشروعك، ودع الأقسام الخمسة تعمل عليها بالترتيب.\n\nبلا مفاتيح: يُعيد كل قسم نسخة تجريبية محلية لرؤية الشكل، مكتوبًا عليها «بلا مفتاح».': 'No projects yet. Tap «New project», write your idea, and let the five departments work through it in order.\n\nWith no keys: each department returns a local demo so you can see the shape, marked «no key».', // l10n:unused
  'تعمل الأقسام الخمسة على مشروعك بالترتيب، وتُخرج وثيقة تصميم، وكود Flutter نصّيًّا، وخطة شكل وهوية، وخطة صوت، وخطة إنتاج وفحص ونص متجر — وكل قسم يُسأل بكلام نوع المشروع: لعبة أو تطبيق أو أداة.\n\nبناء الـAPK يتم على GitHub Actions: تُدخل توكنًا ومستودعًا في «المفاتيح»، ويكتب التطبيق كود المشروع هناك ثم يعيد رابط التنزيل. البناء نفسه على GitHub، لا على الهاتف.\n\nتبقى المفاتيح على هاتفك. وإذا كان قسم بدون مفتاح، يعيد نسخة تجريبية محلية مكتوبًا عليها «بلا مفتاح» لرؤية الشكل فقط.': 'The five departments work through your project in order and produce a design document, Flutter code as text, a look-and-identity plan, a sound plan, and a production plan with a quality check and store text — each department asked in the words of the project type: game, app or tool.\n\nThe APK build runs on GitHub Actions: you enter a token and a repository under «Keys», the app writes the project\'s code there and returns a download link. The build itself is on GitHub, not on the phone.\n\nKeys stay on your phone. If a department has no key, it returns a local demo marked «no key» so you can see the shape only.', // l10n:unused
};

const Map<String, String> enPatterns = {
  'تم على «»': 'Done on «1»',
  'بناء «» · «»': 'Build «1» · «2»',
  'قسم «»: «»': 'Department «1»: «2»',
  'آخر بناء: تشغيل «» · «»': 'Last build: run «1» · «2»',
  'تم بناء ملف APK، والجودة راجعته في الجولة «» — راجع الملاحظات قبل أن تعتبره جاهزًا.': 'The APK is built and Quality reviewed it in round «1» — read the notes before calling it ready.',
  'الترتيب ثابت: «» — وكل قسم يأخذ مخرجات ما قبله.':
      'Order: «1» — each department takes the output of the ones before it.',
  'نسخة تجريبية: «» من «» أقسام — «».':
      'Trial output: «1» of «2» departments — «3»',
  'نسخة تجريبية — «»': 'Trial output — «1»',
  'حُفظ الملف على هاتفك: «» — افتحه لتثبيت التطبيق.':
      'Saved on your phone: «1» — open it to install the app.',
  'تعذّر حفظ ملف الـAPK: «»': 'Could not save the APK file: «1»',
  'الحزمة جاهزة — «» ملف.': 'The pack is ready — «1» files.',
  'الحزمة جاهزة ناقصة — تعذّر تنزيل: «»':
      'The pack is ready but incomplete — did not download: «1»',
  'تعذّر تجهيز الحزمة: «»': 'Could not prepare the pack: «1»',
  'ملف APK بحجم «» كيلوبايت — وهذا ليس تطبيقًا كاملًا، والأرجح أن البناء انقطع. لن يُعرض لك كنسخة صالحة.': 'The APK came out at «1» KB, which is not a complete app; the build most likely stopped partway. It will not be offered to you as a valid build.',
  'اسم مستودع العمل غير صالح: «»': 'Invalid work repository name: «1»',
  'المستودع «» موجود لكنه عام. لا أكتب مشاريعك في مستودع عام — ': 'The repository «1» exists but is public. I do not write your projects into a public repository — ',
  'تعذّر التحقّق من مستودع العمل (HTTP «»).': 'Could not verify the work repository (HTTP «1»).',
  'تعذّر إنشاء مستودع العمل الخاص «» (HTTP «»).': 'Could not create the private work repository «1» (HTTP «2»).',
  'لم أجد الفرع «» — يجب أن يحتوي المستودع على ملف واحد على الأقل.': 'Branch «1» not found — the repository needs at least one file.',
  'تعذّر كتابة الملف «».': 'Could not write the file «1».',
  'سجل البناء غير متاح (HTTP «»).': 'Build log unavailable (HTTP «1»).',
  'GitHub رفض الطلب (403): «»': 'GitHub refused the request (403): «1»',
  'GitHub لم يقبل الطلب (422): «»': 'GitHub did not accept the request (422): «1»',
  'HTTP «» من GitHub.': 'HTTP «1» from GitHub.',
  'مراجعة «» · «»:«»': 'Review «1» · «2»:«3»',
  'اكتمل الرد في «» جولات': 'The reply completed in «1» passes',
  'استُهلك في هذا التشغيل: «» طلب': 'Used in this run: «1» calls',
  'الأقسام: «» من «» انتهت.': 'Departments: «1» of «2» finished.',
  'GitHub ردّ بـ403 على مستودع العمل. التوكن يحتاج صلاحية Administration: Read and write وContents على «»، أو أنشئ المستودع فارغًا مع README من المتصفح ثم اضغط زر شغّل الكل مرة أخرى.':
      'GitHub answered 403 for the work repository. The token needs Administration: Read and write plus Contents on «1», or create the repository empty with a README in the browser and then press run-all again.',
  'قسم البرمجة رجّع «» ملفات بلا lib/main.dart. أعد تشغيله واطلب lib/main.dart مع بقية الملفات.':
      'The code department returned «1» files with no lib/main.dart. Run it again and ask for lib/main.dart with the rest.',
  'المراجعة تقرأ «» لقطات من آخر بناء': 'The review reads «1» screenshots from the last build',
  '«» بايت': '«1» bytes',
  '«» ك.ب': '«1» KB',
  '«» م.ب': '«1» MB',
  'قسم «»': 'Department «1»',
  'نسخة «» · «» · «»:«»': 'Version «1» · «2» · «3»:«4»',
  'يجب أن يكون الاتصال https. العنوان الحالي: «»:// — ': 'The connection must be https. The current address is «1»:// — ',
  'المقبول https فقط. العنوان الحالي يبدأ بـ«»://، وهذا يعني أن المفتاح والمحادثات تنتقل غير مشفّرة.': 'Only https is accepted. The current address starts with «1»://, which means the key and the conversations travel unencrypted.',
  'تعذّر إنشاء المشروع: «»': 'Could not create the project: «1»',
  'تعذّر الإصلاح التلقائي: «»': 'The automatic fix failed: «1»',
  'المزوّد: «»': 'Provider: «1»',
  '«» من «»': '«1» of «2»',
  'في نسخة أحدث: «»': 'Newer version available: «1»',
  'الخطوة «» من ٣': 'Step «1» of 3',
  'يُكتب الكود على «» (خاص)…': 'Writing the code to «1» (private)…',
  'توقّفت الكتابة على GitHub: «»': 'Writing to GitHub stopped: «1»',
  'التشغيل رقم «» بالانتظار…': 'Run «1» is queued…',
  'التشغيل رقم «» يبني الآن…': 'Run «1» is building…',
  'التشغيل رقم «» يبني الآن… («» ث)': 'Run «1» is building… («2»s)',
  'تعذّر قراءة السجل: «»': 'Could not read the log: «1»',
  'التشغيل رقم «» فشل («»).': 'Run «1» failed («2»).',
  'تعذّر فتح الملفات: «»': 'Could not open the files: «1»',
  'لم يُضَف شيء. هذا القسم يقبل: «»': 'Nothing was added. This department accepts: «1»',
  'أُضيف «»، ورُفض «» لأن نوعه لا يناسب هذا القسم.': '«1» added; «2» rejected because the type does not suit this department.',
  'أُضيف «» ملف.': '«1» added.',
  'الطلبات المتوقعة: «» — كل قسم له مزوّد جاهز يستهلك طلبًا واحدًا.': 'Expected calls: «1» — each department has a ready provider that uses one call.',
  'ابدأ («» طلبات)': 'Start («1» calls)',
  'تم الحفظ على GitHub: projects/«».json': 'Saved to GitHub: projects/«1».json',
  'تعذّر الحفظ على GitHub: «»': 'Could not save to GitHub: «1»',
  'قيد التشغيل: «»': 'Running: «1»',
  '«» · «»/٥ أقسام': '«1» · «2»/5 departments',
  '«» ث': '«1»s',
  'المستودع: «»': 'Repository: «1»',
  'لا توجد ملفات — يقبل: «»': 'No files — accepts: «1»',
  'تعذّر فتح الرابط: «»': 'Could not open the link: «1»',
  '«»: بلا سقف': '«1»: no cap',
  '«»: باقي «» اليوم': '«1»: «2» left today',
  '«»/«» خانة': '«1»/«2» slots',
  'المفتاح يعمل · «» موديل': 'Key works · «1» models',
  'فشل: «»': 'Failed: «1»',
  'التوكن يعمل لحساب «» · المستودع «»/«» موجود.': 'Token works for account «1» · repository «2»/«3» exists.',
  'التوكن يعمل لحساب «» · المستودع «»/«» غير موجود. ': 'Token works for account «1» · repository «2»/«3» does not exist. ',
  'نُسخ مشروع ««»» — «» حرفًا. الصقه في أي مكان تريد.': 'Project «1» copied — «2» characters. Paste it anywhere you like.',
  'استُورد مشروع ««»».': 'Project «1» imported.',
  'استُعيد «» مشروع.': '«1» projects restored.',
  'تعذّر القراءة من GitHub: «»': 'Could not read from GitHub: «1»',
  'عنوان «»: «»': '«1» address: «2»',
  '«» · «»«»': '«1» · «2»«3»',
  'اليوم: «» طلب': 'Today: «1» calls',
  'اليوم: «» · باقي «»': 'Today: «1» · «2» left',
  'آخر رفض من المزوّد: «»': 'Last rejection from the provider: «1»',
  '«»/٥ أقسام': '«1»/5 departments',
  'تعذّر القراءة: «»': 'Could not read: «1»',
  'يحتوي على نحو «» سطرًا. ': 'About «1» lines. ',
  'الملفات المذكورة: «». ': 'Files mentioned: «1». ',
  'المستودع «» موجود لكنه عام. لا أكتب مشاريعك في مستودع عام — غيّره إلى خاص أو احذفه، فينشئ التطبيق واحدًا خاصًّا.': 'The repository «1» exists but is public. I do not write your projects into a public repository — make it private or delete it, and the app creates a private one.',
  'مشاريعك وألعابك تُكتب هنا فقط، وهذا المستودع خاص دائمًا. الافتراضي: «». وإن تعذّر الوصول إليه أو إنشاءه، يتوقف ويقول السبب والاسم الصحيح على الشاشة.': 'Your projects and games are written here only, and this repository is always private. Default: «1». If the app cannot reach it or create it, it stops and says the reason and the correct name on screen.',
  'GitHub ردّ بـ403 على مستودع العمل «». التوكن لا يملك وصولًا إليه — أعطه صلاحية Administration: Read and write وContents، أو صحّح الاسم في «المفاتيح» إلى «».': 'GitHub answered 403 for the work repository «1». The token has no access to it — give it Administration: Read and write and Contents, or fix the name in Keys to «2».',
  'GitHub ردّ بـ403 على مستودع العمل «». التوكن لا يملك وصولًا إليه — أعطه صلاحية Administration: Read and write وContents ثم أعد المحاولة.': 'GitHub answered 403 for the work repository «1». The token has no access to it — give it Administration: Read and write and Contents, then try again.',
  'تعذّر التحقّق من مستودع العمل «» (HTTP «»). تحقّق من الشبكة ومن التوكن ثم أعد المحاولة.': 'Could not verify the work repository «1» (HTTP «2»). Check the network and the token, then try again.',
  'dart analyze رفض الكود (المحاولة «» من «») — أرسلت الأخطاء إلى قسم البرمجة ليصلحها، ثم أعيد البناء.': 'dart analyze rejected the code (attempt «1» of «2») — I sent the errors to the code department to fix, then I rebuild.',
  'dart analyze ما زال يرفض الكود بعد «» محاولات إصلاح تلقائي. افتح قسم البرمجة وعدّل الكود يدويًّا، أو اضغط «حلّل الفشل». آخر خطأ: «»': 'dart analyze still rejects the code after «1» automatic repair attempts. Open the code department and fix it by hand, or press "Analyse the failure". Last error: «2»',
  'لم يظهر تشغيل للكوميت — أشغّل سير العمل «» يدويًّا…': 'No run appeared for the commit — starting the workflow «1» manually…',
  'كل المزوّدين رفضوا الطلب: «». آخر خطأ: «»': 'Every provider refused the request: «1». Last error: «2»',
  'لم يظهر أي تشغيل ولم أقدر أشغّل «» يدويًّا. تأكّد من تفعيل Actions على المستودع، ومن وجود الملف «» على الفرع main.': 'No run appeared and I could not start «1» manually. Check that Actions is enabled on the repository, and that the file «2» exists on the main branch.',
  'تعذّر تشغيل سير العمل «» يدويًّا (HTTP «»).': 'Could not start the workflow «1» manually (HTTP «2»).',
  'المستودع «» غير موجود على GitHub. كتبت على «»، وهو مستودع عملك الخاص الفعلي. صحّح الاسم في «المفاتيح» ليتوقف هذا التنبيه.': 'The repository «1» does not exist on GitHub. I wrote to «2», which is your real private work repository. Fix the name in Keys to stop this notice.',
  'مستودع العمل «» غير موجود على GitHub، وتعذّر إنشاءه (HTTP «»). التوكن يحتاج صلاحية إنشاء المستودعات (Administration: Read and write)، أو أنشئ المستودع فارغًا مع README من المتصفح ثم أعد المحاولة. الاسم الصحيح لمستودعك هو «».': 'The work repository «1» does not exist on GitHub, and creating it failed (HTTP «2»). The token needs permission to create repositories (Administration: Read and write), or create the repository empty with a README from the browser, then try again. The correct name for your repository is «3».',
  'مستودع العمل «» غير موجود على GitHub، وتعذّر إنشاءه (HTTP «»). التوكن يحتاج صلاحية إنشاء المستودعات (Administration: Read and write)، أو أنشئ المستودع فارغًا مع README من المتصفح ثم أعد المحاولة.': 'The work repository «1» does not exist on GitHub, and creating it failed (HTTP «2»). The token needs permission to create repositories (Administration: Read and write), or create the repository empty with a README from the browser, then try again.',
  'يجب أن يكون الاتصال https. العنوان الحالي: «»:// — ولا يُرسل المفتاح على اتصال غير مشفّر.': 'The connection must be https. The current address is «1»:// — and the key is not sent over an unencrypted connection.',
  'التوكن يعمل لحساب «» · المستودع «»/«» غير موجود. أنشئه مرة واحدة من المتصفح (فارغًا، ومع README)، ثم ارجع إلى هنا.': 'Token works for account «1» · repository «2»/«3» does not exist. Create it once from the browser (empty, with a README), then come back here.',
  'المزوّد طلب الانتظار «» ثانية قبل إعادة المحاولة — أطول من الحد الذي يقبله الاستوديو. جرّب بعد هذا الوقت.': 'The provider asked us to wait «1» seconds before retrying, which is longer than the Studio accepts. Try again after that.',
  'المزوّد حدّ عدد الرموز بالدقيقة: انتظرنا «» ثانية وأعدنا نفس الطلب «» مرة، وما زال يرفض. أعد المحاولة بعد دقيقة.': 'The provider hit its per-minute token limit: we waited «1» seconds and retried the same request «2» times, and it still refused. Try again in a minute.',
};
