import 'model.dart';
import 'l10n.dart';

/// حزمة النشر: ملخّص بالعربية، ملخّص بالإنجليزية، ونص جاهز للنسخ إلى فيسبوك.
///
/// كل ما هنا مُركَّب من مخرجات الأقسام نفسها، لا نص مخترع ولا وعد جديد.
/// لا ينشر التطبيق شيئًا تلقائيًا: لا يرسل إلى فيسبوك ولا يقرأ تعليقات.
class PublishPack {
  final String titleAr;
  final String summaryAr;
  final String summaryEn;
  final String facebookPost;
  final String linksBlock;
  final String accessNote;
  final List<String> builtItems;
  final List<String> missingItems;

  const PublishPack({
    required this.titleAr,
    required this.summaryAr,
    required this.summaryEn,
    required this.facebookPost,
    required this.linksBlock,
    required this.accessNote,
    required this.builtItems,
    required this.missingItems,
  });

  String get shareText => '$summaryAr\n\n$summaryEn\n\n$linksBlock';

  bool get hasContent => summaryAr.trim().isNotEmpty;
}

/// يبني حزمة النشر من مشروع قائم.
///
/// [repoUrl] رابط المستودع الذي يحمل المشروع، و[releaseUrl] رابط نسخة APK إن وُجد.
/// [privateRepo] صحيح عندما يكون المستودع خاصًّا — عندها تقول الحزمة بصراحة إن
/// الرابط لا يعمل إلا لمن يملك صلاحية عليه.
PublishPack buildPublishPack(
  Project p, {
  required bool privateRepo,
  String repoUrl = '',
  String releaseUrl = '',
}) {
  final done = [
    for (final s in p.stages)
      if (s.status == StageStatus.done && s.output.trim().isNotEmpty) s
  ];
  final builtItems = [for (final s in done) _deptName(s.deptId)];
  final builtItemsEn = [for (final s in done) _deptNameEn(s.deptId)];
  final missingItems = [
    for (final s in p.stages)
      if (s.status != StageStatus.done || s.output.trim().isEmpty)
        _deptName(s.deptId)
  ];
  final missingItemsEn = [
    for (final s in p.stages)
      if (s.status != StageStatus.done || s.output.trim().isEmpty)
        _deptNameEn(s.deptId)
  ];

  final idea = _firstLine(p.idea);
  // l10n:content
  final title = p.title.trim().isEmpty ? 'مشروع بلا عنوان' : p.title.trim();

  final storeAr = _storeText(p, english: false);
  final storeEn = _storeText(p, english: true);

  final b = StringBuffer()
    ..writeln(title)
    ..writeln(idea)
    ..writeln()
    // l10n:content
    ..writeln('ما أُنجز فعلًا في هذا المشروع: ${builtItems.isEmpty ? 'لا شيء بعد' : builtItems.join('، ')}.');
  if (missingItems.isNotEmpty) {
    // l10n:content
    b.writeln('ما لم يُنجز بعد: ${missingItems.join('، ')}.');
  }
  if (storeAr.isNotEmpty) {
    b.writeln();
    // l10n:content
    b.writeln('نص المتجر كما كتبه قسم الجودة:');
    b.writeln(storeAr);
  }
  final summaryAr = b.toString().trim();

  final en = StringBuffer();
  final latinTitle = _isLatin(title) ? title : '';
  final latinIdea = _isLatin(idea) ? idea : '';
  if (latinTitle.isNotEmpty) en.writeln(latinTitle);
  if (latinIdea.isNotEmpty && latinIdea != latinTitle) en.writeln(latinIdea);
  if (latinTitle.isEmpty) {
    en.writeln('Title and one-line idea are in Arabic in the summary above.');
  }
  en
    ..writeln()
    ..writeln(
        'Built so far: ${builtItemsEn.isEmpty ? 'nothing yet' : builtItemsEn.join(', ')}.');
  if (missingItemsEn.isNotEmpty) {
    en.writeln('Not built yet: ${missingItemsEn.join(', ')}.');
  }
  if (storeEn.isNotEmpty) {
    en.writeln();
    en.writeln('Store text from the quality department:');
    en.writeln(storeEn);
  }
  final summaryEn = en.toString().trim();

  final links = StringBuffer();
  // l10n:content
  if (repoUrl.trim().isNotEmpty) links.writeln('المستودع: ${repoUrl.trim()}');
  // l10n:content
  if (releaseUrl.trim().isNotEmpty) links.writeln('نسخة APK: ${releaseUrl.trim()}');
  final linksBlock = links.toString().trim();

  final accessNote = privateRepo
      // l10n:content
      ? 'المستودع خاص: الرابط يعمل فقط لمن أعطيته صلاحية عليه. من لا صلاحية له لن يفتح عنده شيء.'
      // l10n:content
      : 'المستودع عام: الرابط يفتح لأي شخص.';

  final post = StringBuffer()
    ..writeln('$title — $idea')
    ..writeln();
  if (builtItems.isNotEmpty) {
    // l10n:content
    post.writeln('أنجزت حتى الآن: ${builtItems.join('، ')}.');
  }
  if (releaseUrl.trim().isNotEmpty) {
    // l10n:content
    post.writeln('نسخة تجريبية (APK) من هنا: ${releaseUrl.trim()}');
  } else if (repoUrl.trim().isNotEmpty) {
    // l10n:content
    post.writeln('المشروع على GitHub: ${repoUrl.trim()}');
  }
  if (privateRepo) {
    // l10n:content
    post.writeln('الرابط لمشاركة داخلية فقط — يعمل لمن عنده صلاحية على المستودع.');
  }
  post
    ..writeln()
    // l10n:content
    ..writeln('#لعبة #أندرويد #تطوير_ألعاب');

  return PublishPack(
    titleAr: title,
    summaryAr: summaryAr,
    summaryEn: summaryEn,
    facebookPost: post.toString().trim(),
    linksBlock: linksBlock,
    accessNote: accessNote,
    builtItems: builtItems,
    missingItems: missingItems,
  );
}

String _deptNameEn(String id) => switch (id) {
      'design' => 'design document',
      'code' => 'code scaffold',
      'art' => 'art direction',
      'audio' => 'audio plan',
      'quality' => 'production plan and store text',
      _ => id,
    };

String _deptName(String id) => switch (id) {
      'design' => tr('وثيقة التصميم'),
      'code' => tr('هيكل البرمجة'),
      'art' => tr('الاتجاه الفني'),
      'audio' => tr('خطة الصوت'),
      'quality' => tr('خطة الإنتاج ونص المتجر'),
      _ => id,
    };

String _firstLine(String s) {
  for (final line in s.split('\n')) {
    final t = line.trim();
    if (t.isNotEmpty) return t;
  }
  return '';
}

/// يستخرج نص المتجر من مخرجات قسم الجودة. القسم يكتب العربي والإنجليزي في نفس
/// المخرج، فنفصل السطور اللاتينية عن العربية بدل اختراع ترجمة.
String _storeText(Project p, {required bool english}) {
  String? out;
  for (final s in p.stages) {
    if (s.deptId != 'quality' || s.status != StageStatus.done) continue;
    out = s.output;
  }
  if (out == null || out.trim().isEmpty) return '';
  final picked = <String>[];
  for (final line in out.split('\n')) {
    final t = line.trim();
    if (t.isEmpty) continue;
    final latin = _latinRatio(t);
    if (english && latin > 0.6) picked.add(t.replaceFirst(RegExp(r'^[.:\-\s]+'), ''));
    if (!english && latin < 0.2 && _arabicRatio(t) > 0.3) picked.add(t);
  }
  // نتوقف عند أول عشر أسطر حتى لا يتحول الملخّص إلى نسخة من المخرج كله.
  final capped = picked.take(10).toList();
  return capped.join('\n').trim();
}

double _latinRatio(String s) {
  var latin = 0, letters = 0;
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    if (RegExp(r'[A-Za-z]').hasMatch(ch)) {
      latin++;
      letters++;
    } else if (_isArabic(r)) {
      letters++;
    }
  }
  return letters == 0 ? 0 : latin / letters;
}

double _arabicRatio(String s) {
  var arabic = 0, letters = 0;
  for (final r in s.runes) {
    if (_isArabic(r)) {
      arabic++;
      letters++;
    } else if (RegExp(r'[A-Za-z]').hasMatch(String.fromCharCode(r))) {
      letters++;
    }
  }
  return letters == 0 ? 0 : arabic / letters;
}

bool _isArabic(int r) => r >= 0x0600 && r <= 0x06FF;

/// هل النص لاتيني غالبًا؟ نستخدمه لتفادي ترجمة آلية ركيكة.
bool _isLatin(String s) {
  final t = s.trim();
  return t.isNotEmpty && _latinRatio(t) > 0.6;
}
