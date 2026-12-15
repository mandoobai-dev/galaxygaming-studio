import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _T implements Transport {
  final List<String> urls = [];
  String _reply(String u) {
    if (u.contains('anthropic')) return '{"content":[{"type":"text","text":"x"}]}';
    if (u.contains('generativelanguage')) {
      return '{"candidates":[{"content":{"parts":[{"text":"x"}]}}]}';
    }
    return '{"choices":[{"message":{"content":"x"}}]}';
  }
  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async {
    urls.add(u);
    return HttpResult(200, _reply(u));
  }
  @override
  Future<HttpResult> get(String u, Map<String, String> h) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async => HttpResult(200, '{}');
  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async => HttpResult(200, '{}');
}

StudioSettings _ready() => StudioSettings.defaults().copyWith(providers: {
      for (final k in ProviderKind.values)
        k: ProviderConfig(
            kind: k,
            apiKey: 'd',
            model: 'm',
            baseUrl: k == ProviderKind.custom ? 'https://api.example.com/v1' : ''),
    });

void main() {
  test('نوع المشروع يُحفظ ويُقرأ', () {
    final p = Project.create('أداة حساب', 'تجمع الأرقام', type: ProjectType.tool);
    final back = Project.fromJson(p.toJson());
    expect(back.type, ProjectType.tool);
    expect(Project.fromJson({'id': 'x', 'title': 't', 'idea': 'i'}).type,
        ProjectType.game);
  });

  test('اللعبة تشغّل الأقسام الخمسة', () async {
    final t = _T();
    final out = await StudioEngine(t).run(
        Project.create('لعبة', 'فكرة'), _ready());
    expect(t.urls.length, departments.length);
    expect(out.stages.every((s) => s.status == StageStatus.done), isTrue);
  });

  test('الأقسام الخمسة تعمل في كل نوع — اللي يتغيّر ما يُطلب منها', () async {
    for (final type in ProjectType.values) {
      final t = _T();
      final out = await StudioEngine(t).run(
          Project.create('منتج', 'فكرة', type: type), _ready());
      expect(t.urls.length, departments.length, reason: 'طلبات $type');
      final done = out.stages
          .where((s) => s.status == StageStatus.done)
          .map((s) => s.deptId);
      expect(done, containsAll(departmentOrder), reason: 'أقسام $type');
    }
  });

  test('كل نوع يُسأل بكلامه: لا حلقة لعب لأداة، ولا ورقة أسلوب لعبة لتطبيق', () {
    final game = buildUserPrompt(departmentFor(ProjectType.game, 'code')!,
        Project.create('لعبة', 'فكرة'), const []);
    final app = buildUserPrompt(departmentFor(ProjectType.app, 'code')!,
        Project.create('تطبيق', 'فكرة', type: ProjectType.app), const []);
    final tool = buildUserPrompt(departmentFor(ProjectType.tool, 'code')!,
        Project.create('أداة', 'فكرة', type: ProjectType.tool), const []);

    // اللعبة: حلقة أساسية، وورقة أسلوب بلغة اللعبة.
    expect(game, contains('الحلقة الأساسية'));
    expect(game, contains('ورقة أسلوب'));
    expect(game, contains('لعبة محددة'));
    // التطبيق: شاشات وهوية واجهة، وبلا ورقة أسلوب لعبة.
    expect(app, contains('تطبيق جوال'));
    expect(app, contains('هوية واجهة'));
    expect(app, isNot(contains('ورقة أسلوب')));
    expect(app, isNot(contains('الحلقة الأساسية')));
    // الأداة: مهمة واحدة، وخانة الشكل اختيارية لا إلزامية.
    expect(tool, contains('أداة جوال'));
    expect(tool, contains('ورقة شكل'));
    expect(tool, contains('وهذا طبيعي'));
    expect(tool, isNot(contains('ورقة أسلوب')));
    expect(tool, isNot(contains('الحلقة الأساسية')));
  });

  test('اسم القسم يتغيّر مع النوع، والمعرّف والرقم يبقون', () {
    expect(departmentFor(ProjectType.game, 'design')!.name, 'تصميم اللعبة');
    expect(departmentFor(ProjectType.app, 'design')!.name, 'تصميم التطبيق');
    expect(departmentFor(ProjectType.tool, 'design')!.name, 'تصميم الأداة');
    expect(departmentFor(ProjectType.tool, 'art')!.name, 'الواجهة والأيقونة');
    expect(departmentFor(ProjectType.app, 'art')!.name, 'الهوية البصرية والواجهة');
    for (final type in ProjectType.values) {
      for (final d in departments) {
        final copy = departmentFor(type, d.id)!;
        expect(copy.id, d.id);
        expect(copy.number, d.number);
        expect(copy.defaultProvider, d.defaultProvider);
      }
    }
  });

  test('المخرجات التجريبية تحكي نوع المشروع', () {
    final tool = Project.create('أداة', 'فكرة', type: ProjectType.tool);
    final game = Project.create('لعبة', 'فكرة');
    final toolDesign = demoOutput(departmentFor(ProjectType.tool, 'design')!, tool);
    final gameDesign = demoOutput(departmentFor(ProjectType.game, 'design')!, game);
    expect(toolDesign, contains('أداة'));
    expect(toolDesign, isNot(contains('اللاعب')));
    expect(gameDesign, contains('اللاعب'));
  });

  test('نوع المشروع يظهر في مطالبة القسم', () {
    final prompt = buildUserPrompt(
        departmentById('code')!,
        Project.create('أداة', 'فكرة', type: ProjectType.tool),
        const []);
    expect(prompt, contains('أداة جوال'));
  });

  test('الفن يبقى ممكنًا عند الطلب اليدوي لتطبيق', () async {
    final t = _T();
    await StudioEngine(t).run(
        Project.create('منتج', 'فكرة', type: ProjectType.app), _ready(),
        only: 'art');
    expect(t.urls.length, 1);
  });

  test('النوع يبقى مع كل تعديل — لا يرجع المشروع لعبة من نفسه', () {
    final p = Project.create('أداة', 'فكرة', type: ProjectType.tool);
    ProjectType t(Project x) => x.type;

    expect(t(p.withStyleSheet('ألوان')), ProjectType.tool);
    expect(t(p.withDirection('design', 'دقّق الخطوات')), ProjectType.tool);
    expect(
        t(p.withStage(const StageRun(
            deptId: 'design',
            status: StageStatus.done,
            output: 'وثيقة'))),
        ProjectType.tool);
    expect(
        t(p.withFile(const DeptFile(
            id: 'f1',
            deptId: 'shared',
            name: 'a.png',
            kind: 'image',
            path: '/tmp/a.png',
            bytes: 10))),
        ProjectType.tool);
    expect(t(p.withVersion(p.snapshot('all'))), ProjectType.tool);
    expect(
        t(p.withReview(ReviewRound(
            n: 1,
            at: DateTime(2026, 12, 15),
            notes: const {'design': 'نقطة'},
            before: const {},
            after: const {}))),
        ProjectType.tool);
    expect(t(p.cleared()), ProjectType.tool);
    expect(t(p.restore(p.snapshot('all'))), ProjectType.tool);
    expect(Project.fromJson(p.toJson()).type, ProjectType.tool);
  });
}
