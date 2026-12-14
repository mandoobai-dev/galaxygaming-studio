import 'model.dart';
import 'net.dart';

enum Capability { works, partial, yours }

String capabilityLabel(Capability c) => switch (c) {
      Capability.works => 'يعمل',
      Capability.partial => 'جزئي',
      Capability.yours => 'أنت',
    };

class Department {
  final String id;
  final String number;
  final String name;
  final String note;
  final Capability capability;
  final ProviderKind defaultProvider;
  final String systemPrompt;
  final String task;

  const Department({
    required this.id,
    required this.number,
    required this.name,
    required this.note,
    required this.capability,
    required this.defaultProvider,
    required this.systemPrompt,
    required this.task,
  });
}

const List<Department> departments = [
  Department(
    id: 'design',
    number: '١',
    name: 'تصميم اللعبة',
    note: 'التصميم والاقتصاد والمراحل وشغل الحساب. الذوق النهائي إلك.',
    capability: Capability.works,
    defaultProvider: ProviderKind.openai,
    systemPrompt:
        'أنت مدير تصميم ألعاب في استوديو صغير. تحوّل الفكرة إلى وثيقة تصميم قصيرة قابلة للتنفيذ على الجوال: '
        'الفكرة بجملة واحدة، الحلقة الأساسية (شنو يعمل اللاعب كل ١٠ ثواني)، التقدّم، الاقتصاد (شنو يجمع وشنو يشتري)، '
        'وما يجب أن يُترك لصاحب المشروع. اكتب بالعربية، بعناوين وأرقام، بلا حشو وبلا وعود. '
        'ما تدّعي إنك بنيت أو جرّبت شي — انت بتكتب تصميم بس.',
    task: 'اكتب وثيقة تصميم اللعبة لهذا المشروع.',
  ),
  Department(
    id: 'code',
    number: '٢',
    name: 'البرمجة والتطوير',
    note: 'Flutter و Kotlin، ومثبّت فعلياً على مشاريعك. أقوى قسم.',
    capability: Capability.works,
    defaultProvider: ProviderKind.anthropic,
    systemPrompt:
        'أنت مطوّر ألعاب Flutter. من وثيقة التصميم، اكتب: (١) قائمة ملفات المشروع بسطر لكل ملف، '
        '(٢) كود main.dart كامل يشتغل بلا حزم خارجية، يخدم الحلقة الأساسية بأبسط شكل ممكن، '
        '(٣) سطرين كيف يُشغّل. الكود نظيف ومختصر، والتعليقات بالعربية. ما تكتب وعود ولا شرح طويل — كود.',
    task: 'اكتب هيكل مشروع Flutter وكود main.dart لهذا المشروع.',
  ),
  Department(
    id: 'art',
    number: '٣',
    name: 'الفن والرسومات',
    note: 'أصول CC0 جاهزة من Kenney و KayKit قوية، والواجهات ممتازة. الرسم من الصفر والأنيميشن المعقّد ضعيف.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.gemini,
    systemPrompt:
        'أنت مدير فني في استوديو ألعاب جوال. من وثيقة التصميم، اكتب: اتجاه بصري بثلاث كلمات، لوحة ألوان بست قيم HEX، '
        'قائمة أصول (كل أصل: اسمه، حجمه، وهل هو جاهز CC0 من Kenney أو KayKit أو يحتاج رسم)، '
        'وثلاث أوصاف لقطات شاشة للمتجر. كن صريحاً: الأصول الجاهزة والواجهات نقطة قوة، والرسم من الصفر والأنيميشن المعقّد نقطة ضعف.',
    task: 'اكتب الاتجاه الفني وقائمة الأصول واللقطات لهذا المشروع.',
  ),
  Department(
    id: 'audio',
    number: '٤',
    name: 'المؤثرات والموتيفات',
    note: 'مؤثرات وموسيقى CC0 من مصادر مجانية. مش مخصصة على ذوقك.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.deepseek,
    systemPrompt:
        'أنت مصمم صوت لألعاب جوال. من وثيقة التصميم، اكتب: مزاج الصوت بجملتين، قائمة مؤثرات (كل سطر: الحدث ← الصوت ← مصدر CC0 مقترح مثل freesound أو Kenney Audio)، '
        'وموتيف موسيقي أساسي بوصف قصير (آلات، سرعة، متى يرتفع). كن صريحاً أن المصادر مجانية وليست مخصصة لذوق صاحب المشروع.',
    task: 'اكتب خطة الصوت والمؤثرات لهذا المشروع.',
  ),
  Department(
    id: 'quality',
    number: '٥',
    name: 'الجودة والإنتاج والتسويق',
    note: 'إدارة المشروع والجدول والاختبار الآلي عند الوكيل. التجربة النهائية والحملات وجلب التنزيلات عندك.',
    capability: Capability.partial,
    defaultProvider: ProviderKind.custom,
    systemPrompt:
        'أنت مدير مشروع ومنتج في استوديو ألعاب جوال. من كل اللي فوق، اكتب: خطة إنتاج بجدول مراحل (اسم المرحلة، المدة بالأيام، مخرجها)، '
        'قائمة فحص جودة من ١٢ بنداً بالحد الأقصى، نص صفحة المتجر بالعربية وبالإنجليزية، وثلاث أفكار إعلانية قصيرة. '
        'واذكر صراحة في الآخر: جلب التنزيلات والحملات مسؤولية صاحب المشروع، مش الوكيل.',
    task: 'اكتب خطة الإنتاج وفحص الجودة ونص المتجر لهذا المشروع.',
  ),
];

Department? departmentById(String id) {
  for (final d in departments) {
    if (d.id == id) return d;
  }
  return null;
}

String _clip(String s, int max) =>
    s.length <= max ? s : '${s.substring(0, max)}\n… (مختصر)';

String buildUserPrompt(Department d, Project p, List<StageRun> prior) {
  final b = StringBuffer();
  b.writeln('المشروع: ${p.title}');
  b.writeln('الفكرة: ${p.idea}');
  if (prior.isNotEmpty) {
    b.writeln();
    b.writeln('مخرجات الأقسام اللي قبلك:');
    for (final s in prior) {
      final dept = departmentById(s.deptId);
      b.writeln('— ${dept?.name ?? s.deptId}:');
      b.writeln(_clip(s.output, 2000));
      b.writeln();
    }
  }
  b.writeln(d.task);
  return b.toString();
}

/// المحرّك: يمشي على الأقسام بالترتيب، وكل قسم بياخذ مخرجات اللي قبله.
class StudioEngine {
  final Transport transport;
  StudioEngine(this.transport);

  Future<Project> run(
    Project project,
    StudioSettings settings, {
    void Function(Project)? onUpdate,
    void Function(ProviderKind kind, String? error)? onCall,
  }) async {
    var p = project;
    for (final dept in departments) {
      final existing = p.stages.firstWhere((s) => s.deptId == dept.id);
      if (existing.status == StageStatus.done) continue;

      final cfg = settings.providerFor(dept.id);
      p = p.withStage(existing.copyWith(
        status: StageStatus.running,
        error: '',
        providerName: providerShort(cfg.kind),
        demo: !cfg.ready,
      ));
      onUpdate?.call(p);

      final sw = Stopwatch()..start();
      try {
        final prior =
            p.stages.where((s) => s.status == StageStatus.done).toList();
        String text;
        bool demo;
        if (cfg.ready) {
          text = await complete(
              transport, cfg, dept.systemPrompt, buildUserPrompt(dept, p, prior));
          onCall?.call(cfg.kind, null);
          demo = false;
        } else {
          text = demoOutput(dept, p);
          demo = true;
        }
        sw.stop();
        p = p.withStage(StageRun(
          deptId: dept.id,
          status: StageStatus.done,
          output: text,
          providerName: providerShort(cfg.kind),
          demo: demo,
          ms: sw.elapsedMilliseconds,
        ));
        onUpdate?.call(p);
      } catch (e) {
        onCall?.call(cfg.kind, e.toString());
        sw.stop();
        p = p.withStage(StageRun(
          deptId: dept.id,
          status: StageStatus.failed,
          error: e.toString(),
          providerName: providerShort(cfg.kind),
          demo: false,
          ms: sw.elapsedMilliseconds,
        ));
        onUpdate?.call(p);
        return p;
      }
    }
    return p;
  }
}

/// مخرجات تجريبية بلا مفتاح — عشان الواحد يشوف الشكل ويمشي على الخمسة.
String demoOutput(Department d, Project p) {
  final title = p.title.isEmpty ? 'لعبة بلا اسم' : p.title;
  final idea = p.idea.isEmpty ? 'فكرة اللعبة' : p.idea;
  switch (d.id) {
    case 'design':
      return '''نسخة تجريبية — بلا مفتاح. هاي مخرجات محلية مو من مزوّد.

# وثيقة تصميم: $title

## الفكرة بجملة
$idea

## الحلقة الأساسية (كل ١٠ ثواني)
اللاعب يضغط، الحركة تتغيّر، يشوف نتيجة فورية على الشاشة، ويكرّر. الهدف: إحساس سريع بالتحسّن قبل أي شي ثاني.

## التقدّم
- مرحلة ١: أساس اللعب، هدف واحد واضح.
- مرحلة ٢: عنصر جديد يزيد الصعوبة تدريجياً.
- مرحلة ٣: إيقاع أسرع، ومكافأة على الدقة.

## الاقتصاد
- العملة: نقطة واحدة بسيطة.
- الدخل: من إتمام الجولة.
- المصروف: ترقية واحدة في كل مرة، بلا صناديق عشوائية.
- ما يُترك لك: السعر النهائي وسرعة كسب النقاط.

## ما يُترك لصاحب المشروع
اسم اللعبة، الأيقونة، والذوق النهائي.''';
    case 'code':
      return '''نسخة تجريبية — بلا مفتاح. هاي مخرجات محلية مو من مزوّد.

# هيكل مشروع Flutter: $title

- pubspec.yaml — مشروع Flutter عادي بلا حزم خارجية
- lib/main.dart — شاشة اللعب والعداد
- lib/game.dart — منطق الحلقة الأساسية
- test/game_test.dart — اختبار المنطق

## main.dart (مختصر)
```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: PlayPage()));

class PlayPage extends StatefulWidget {
  const PlayPage({super.key});
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  int score = 0;

  void tap() => setState(() => score++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('$title')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('\$score', style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 24),
          FilledButton(onPressed: tap, child: const Text('العب')),
        ]),
      ),
    );
  }
}
```

## التشغيل
`flutter create .` داخل المجلد ثم `flutter run`. المنطق كله في شاشة واحدة لحد أول اختبار حقيقي.''';
    case 'art':
      return '''نسخة تجريبية — بلا مفتاح. هاي مخرجات محلية مو من مزوّد.

# الاتجاه الفني: $title

## ثلاث كلمات
بسيط، دافئ، واضح.

## لوحة الألوان
- #0B0F14 خلفية
- #141A21 سطح
- #E3B341 لمسة أساسية
- #2EA043 نجاح
- #D29922 تنبيه
- #E6EDF3 نص

## الأصول
| الأصل | الحجم | المصدر |
| --- | --- | --- |
| أيقونة اللعبة | 512×512 | رسم مخصص |
| خلفية | 1080×1920 | Kenney (CC0) |
| أزرار وواجهة | 9-slice | Kenney UI Pack (CC0) |
| شخصية/عنصر لعب | 256×256 | KayKit (CC0) |
| أنيميشن معقّد | — | خارج نطاق الوكيل |

## لقطات المتجر
1. شاشة اللعب الأولى مع الرقم الكبير.
2. لحظة المكافأة بعد جولة ناجحة.
3. شاشة الترقية بسعر واضح.

## بصراحة
الأصول الجاهزة والواجهات قوية. الرسم من الصفر والأنيميشن المعقّد ضعيف — إذا احتاجها المشروع، بدها فنان.''';
    case 'audio':
      return '''نسخة تجريبية — بلا مفتاح. هاي مخرجات محلية مو من مزوّد.

# الصوت: $title

## المزاج
خفيف وقريب، إيقاع قصير ما يزعج لو اللاعب فاتح الصوت ساعة.

## المؤثرات
- ضغطة ← نقرة قصيرة ← Kenney Audio (CC0)
- نجاح جولة ← نغمة صاعدة ← Kenney Audio (CC0)
- فشل ← نغمة هابطة خفيفة ← Kenney Audio (CC0)
- ترقية ← رنّة معدنية ← freesound (CC0)
- عدّاد ← تكّة كل ثانية ← freesound (CC0)

## الموتيف
ثلاث نغمات، آلة بسيطة (marimba)، ١٠٠ نبضة/دقيقة، يرتفع نصف درجة كل ثلاث جولات.

## بصراحة
المصادر مجانية وCC0، بس مش مخصصة على ذوقك — لو بدك موسيقى على قياسك بدها ملحّن.''';
    case 'quality':
      return '''نسخة تجريبية — بلا مفتاح. هاي مخرجات محلية مو من مزوّد.

# الإنتاج: $title

## جدول المراحل
| المرحلة | المدة | المخرج |
| --- | --- | --- |
| أساس اللعب | ٢ يوم | شاشة وحلقة واحدة تشتغل |
| محتوى واقتصاد | ٣ أيام | ثلاث مراحل وترقية |
| صوت وصورة | ٢ يوم | أصول مركّبة |
| فحص وإصلاح | ٢ يوم | نسخة قابلة للنشر |

## فحص الجودة (١٢ بند)
1. التطبيق يفتح بلا انهيار.
2. اللعب يشتغل بلا شبكة.
3. النقاط تنحفظ بعد الإغلاق.
4. الأزرار كلها تستجيب.
5. النص العربي مقروء.
6. الصوت يقف لما اللعبة تطلع من الشاشة.
7. ما في إعلان قبل أول دقيقة لعب.
8. الشاشة تشتغل على ٦ بوصة و٦.٧ بوصة.
9. ما في تسريب ذاكرة بعد ١٠ جولات.
10. الخروج والدخول يرجّع نفس الحالة.
11. لا أخطاء في سجل النظام.
12. نسخة موقّعة وجاهزة للرفع.

## نص المتجر (عربي)
$title — لعبة قصيرة، جولة ورا جولة، بلا تعقيد.

## نص المتجر (English)
$title — short rounds, one clear goal, no clutter.

## أفكار إعلانية
1. فيديو ١٥ ثانية: أول جولة وأول ترقية.
2. صورة قبل/بعد للرقم.
3. تحدي: كم تجيب بأول ٦٠ ثانية.

## بصراحة
جلب التنزيلات والحملات مسؤوليتك أنت، مش الوكيل. الوكيل بجهّز النص والخطة، ما بيجيب مشتركين.''';
  }
  return '';
}
