import 'model.dart';

/// بوابات قبل التسليم: لا نسلّم بناءً مكسورًا ولا نشغّل الجودة على مشروع ناقص.

/// فحص ملفات البناء بعد نجاح التشغيل.
///
/// نتحقق من وجود الـAPK وحجمه المعقول، ونرجع سببًا واضحًا بدل رابط ميت.
String? buildGateProblem(Map<String, int> assets) {
  final apk = assets.entries
      .where((e) => e.key.toLowerCase().endsWith('.apk'))
      .toList();
  if (apk.isEmpty) {
    return 'التشغيل نجح بس ما طلع أي ملف APK. افتح التشغيل على GitHub وشوف خطوة البناء.';
  }
  final biggest = apk.map((e) => e.value).reduce((a, b) => a > b ? a : b);
  if (biggest < 1024 * 1024) {
    return 'ملف الـAPK اللي طلع حجمه ${(biggest / 1024).round()} كيلوبايت — هذا مو تطبيق كامل، غالبًا البناء انقطع. ما ينعرض لك كنسخة شغالة.';
  }
  return null;
}

/// فحوص قبل تشغيل قسم الجودة: الجودة تقرأ كل اللي قبله، فإذا النص ناقص
/// مخرجها بيطلع عام. نقول شنو الناقص قبل ما ينصرف أي طلب.
List<String> qualityPreflight(Project p, {bool isGame = true}) {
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
    issues.add('وثيقة التصميم ناقصة — الجودة بتكتب خطة إنتاج بلا أساس.');
  }
  if (outOf('code').isEmpty) {
    issues.add('مخرج البرمجة ناقص — ما في شي تنفحص جودته.');
  }
  if (isGame && outOf('art').isEmpty) {
    issues.add('الاتجاه الفني ناقص — نص المتجر راح يطلع بلا وصف بصري.');
  }
  if (p.manifest['idea'].isEmpty) {
    issues.add('خانة «الفكرة» في البيان المشترك فاضية.');
  }
  if (p.manifest['loop'].isEmpty) {
    issues.add('خانة «الحلقة الأساسية» فاضية — الجودة ما بتعرف اللاعب شو بيعمل.');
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
    issues.add('ما في كود من قسم البرمجة — البناء يحتاج main.dart أولًا.');
  }
  return issues;
}
