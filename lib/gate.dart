import 'model.dart';
import 'l10n.dart';

/// بوابات قبل التسليم: لا نسلّم بناءً مكسورًا ولا نشغّل الجودة على مشروع ناقص.

/// فحص ملفات البناء بعد نجاح التشغيل.
///
/// نتحقق من وجود الـAPK وحجمه المعقول، ونرجع سببًا واضحًا بدل رابط ميت.
String? buildGateProblem(Map<String, int> assets) {
  final apk = assets.entries
      .where((e) => e.key.toLowerCase().endsWith('.apk'))
      .toList();
  if (apk.isEmpty) {
    return tr('نجح التشغيل، لكنه لم يُخرج أي ملف APK. افتح التشغيل على GitHub وراجع خطوة البناء.');
  }
  final biggest = apk.map((e) => e.value).reduce((a, b) => a > b ? a : b);
  if (biggest < 1024 * 1024) {
    return tr('ملف APK بحجم ${(biggest / 1024).round()} كيلوبايت — وهذا ليس تطبيقًا كاملًا، والأرجح أن البناء انقطع. لن يُعرض لك كنسخة صالحة.');
  }
  // AAB جزء من التسليم (رفع Play): غيابه أو صغره نقص يُقال، لا يُتجاهل.
  final aab = assets.entries
      .where((e) => e.key.toLowerCase().endsWith('.aab'))
      .toList();
  if (aab.isEmpty) {
    return tr('نجح التشغيل وأخرج APK، لكنه لم يُخرج ملف AAB لرفع Play. افتح التشغيل على GitHub وراجع خطوة البناء.');
  }
  final biggestAab = aab.map((e) => e.value).reduce((a, b) => a > b ? a : b);
  if (biggestAab < 1024 * 1024) {
    return tr('ملف AAB بحجم ${(biggestAab / 1024).round()} كيلوبايت — وهذا ليس حزمة كاملة، والأرجح أن البناء انقطع. لن يُعرض لك كنسخة صالحة.');
  }
  return null;
}

/// فحوص قبل تشغيل قسم الجودة: الجودة تقرأ كل اللي قبله، فإذا النص ناقص
/// مخرجها بيطلع عام. نقول شنو الناقص قبل ما ينصرف أي طلب.
List<String> qualityPreflight(Project p, {bool? isGame}) {
  // النوع من المشروع نفسه: تطبيق أو أداة لا نتكلّم عنهما بكلام اللاعب.
  final game = isGame ?? (p.type == ProjectType.game);
  final issues = <String>[];
  String outOf(String id) {
    for (final s in p.stages) {
      if (s.deptId == id) {
        return s.status == StageStatus.done ? s.output.trim() : '';
      }
    }
    return '';
  }

  if (outOf('design').isEmpty) {
    issues.add(tr('وثيقة التصميم ناقصة — ستكتب الجودة خطة إنتاج بلا أساس.'));
  }
  if (outOf('code').isEmpty) {
    issues.add(tr('مخرج البرمجة ناقص — لا يوجد ما تُفحص جودته.'));
  }
  if (game && outOf('art').isEmpty) {
    issues.add(tr('الاتجاه الفني ناقص — سيخرج نص المتجر بلا وصف بصري.'));
  }
  if (p.manifest['idea'].isEmpty) {
    issues.add(tr('خانة «الفكرة» في البيان المشترك فارغة.'));
  }
  if (p.manifest['loop'].isEmpty) {
    issues.add(game
        ? tr('خانة «الحلقة الأساسية» فارغة — فلا تعرف الجودة ما يفعله اللاعب.')
        : tr('خانة «الحلقة الأساسية» فارغة — فلا تعرف الجودة ما يفعله المستخدم.'));
  }
  return issues;
}

/// فحوص قبل البناء: الكود لازم يكون موجود، وإلا البناء بيفشل بعد الصرف.
List<String> buildPreflight(Project p) {
  final issues = <String>[];
  var hasCode = false;
  for (final s in p.stages) {
    if (s.deptId == 'code' && s.status == StageStatus.done && s.output.trim().isNotEmpty) {
      hasCode = true;
    }
  }
  if (!hasCode) {
    issues.add(tr('لا يوجد كود من قسم البرمجة — والبناء يحتاج main.dart أولًا.'));
  }
  return issues;
}
