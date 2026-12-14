// صور مرجعية لمشروع «برج الأرقام» — تُستخدم في فيديو الشرح.
// كل صورة حالة حقيقية من التطبيق، لا رسم يدوي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/home_page.dart';
import 'package:game_studio/ui/onboarding_page.dart';
import 'package:game_studio/ui/project_page.dart';

import 'ui_harness.dart';

const String _title = 'برج الأرقام';
const String _idea = 'لعبة قصيرة: جولة واحدة، أرقام تتساقط، وترقية واحدة في النهاية.';

StageRun _stage(String id, String out, {StageStatus status = StageStatus.done}) =>
    StageRun(deptId: id, status: status, output: out, providerName: '');

Project _project({
  StageStatus designStatus = StageStatus.done,
  bool withReview = false,
}) =>
    Project(
      id: 'video-1',
      title: _title,
      idea: _idea,
      createdAt: DateTime(2026, 12, 14),
      styleSheet: 'مسطّح، ألوان دافئة، شخصيات بسيطة، بلا تفاصيل زائدة.',
      stages: [
        _stage('design',
            'وثيقة تصميم: جولة ٦٠ ثانية، ثلاث موجات، ترقية واحدة في النهاية.',
            status: designStatus),
        _stage('code', 'main.dart — ١٨٠ سطرًا، بلا حزم خارجية، يخدم الحلقة الأساسية.'),
        _stage('art', 'اتجاه بصري: مسطّح ودافئ. لوحة: #0E141B #E3B341 #2EA043 #DA3633 #8B98A5 #E6EDF3.'),
        _stage('audio', 'مزاج صوتي هادئ، ثلاث مؤثرات من Kenney Audio، موتيف بسيط.'),
        _stage('quality',
            'خطة إنتاج بثلاث مراحل. فحص جودة من ١٢ بندًا. نص المتجر بالعربية والإنجليزية.'),
      ],
      manifest: const ProjectManifest({
        'idea': 'برج أرقام بجولة قصيرة',
        'loop': 'اسحب رقمًا وأفلته في مكانه',
        'controls': 'لمس وسحب',
        'tech': 'Flutter بلا حزم خارجية',
        'style': 'مسطّح ودافئ',
        'palette': '#0E141B · #E3B341',
        'assets': 'Kenney UI Pack · Cairo',
      }),
      reviews: withReview
          ? <ReviewRound>[
              ReviewRound(
                n: 1,
                at: DateTime(2026, 12, 14, 12),
                notes: {
                  'design': 'الحلقة واضحة، ينقص وصف الترقية.',
                  'code': 'أضف حالة النهاية وأعد ضبط النقاط.',
                  'art': 'اللوحة جيدة، كبّر الأرقام.',
                  'audio': 'المؤثرات كافية، ينقص صوت الفوز.',
                  'quality': 'أضف بندًا عن الأداء على الأجهزة الضعيفة.',
                },
                before: {
                  for (final id in ['design', 'code', 'art', 'audio', 'quality'])
                    id: 'مخرج أول قصير.'
                },
                after: {
                  for (final id in ['design', 'code', 'art', 'audio', 'quality'])
                    id: 'مخرج بعد الملاحظات، أطول وأدق.'
                },
              )
            ]
          : const <ReviewRound>[],
        );

/// مزوّدون «جاهزون» صوريًّا حتى تظهر الخطة بخمسة طلبات، بلا أي نداء شبكة.
Future<void> _readyProviders(AppState state) async {
  final providers = <ProviderKind, ProviderConfig>{
    ProviderKind.openai:
        const ProviderConfig(kind: ProviderKind.openai, apiKey: 'demo', model: 'gpt-4o-mini'),
    ProviderKind.anthropic:
        const ProviderConfig(kind: ProviderKind.anthropic, apiKey: 'demo', model: 'claude-sonnet'),
    ProviderKind.gemini:
        const ProviderConfig(kind: ProviderKind.gemini, apiKey: 'demo', model: 'gemini-2.0-flash'),
    ProviderKind.deepseek:
        const ProviderConfig(kind: ProviderKind.deepseek, apiKey: 'demo', model: 'deepseek-chat'),
    ProviderKind.custom: const ProviderConfig(
        kind: ProviderKind.custom,
        apiKey: 'demo',
        model: 'manus-endpoint',
        baseUrl: 'https://api.example.com/v1'),
  };
  await state.saveSettings(
      state.settings.copyWith(providers: providers));
}

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('home-full', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(renderWrap(state, const HomePage()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomePage),
        matchesGoldenFile('goldens/video/home-full.png'));
  });

  testWidgets('home-projects', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await state.upsertProject(_project());
    await tester.pumpWidget(renderWrap(state, const HomePage()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -1500));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomePage),
        matchesGoldenFile('goldens/video/home-projects.png'));
  });

  testWidgets('firstrun-idea', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(renderWrap(state, const OnboardingPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, _title);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'التالي'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, _idea);
    await tester.pumpAndSettle();
    await expectLater(find.byType(OnboardingPage),
        matchesGoldenFile('goldens/video/firstrun-idea.png'));
  });

  testWidgets('project-plan', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1580);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await _readyProviders(state);
    final p = Project(
      id: 'video-2',
      title: _title,
      idea: _idea,
      createdAt: DateTime(2026, 12, 14),
      stages: [for (final d in ['design', 'code', 'art', 'audio', 'quality'])
        StageRun(deptId: d)],
    );
    await tester.pumpWidget(renderWrap(state, ProjectPage(project: p)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'شغّل الأقسام الخمسة'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/video/project-plan.png'));
  });

  testWidgets('project-running', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 1400);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    final p = _project(designStatus: StageStatus.running);
    await tester.pumpWidget(
        renderWrap(state, ProjectPage(project: p, debugRunning: true)));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/video/project-running.png'));
  });

  testWidgets('project-review', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2600);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(
        renderWrap(state, ProjectPage(project: _project(withReview: true))));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -2200));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/video/project-review.png'));
  });

  testWidgets('project-build', (tester) async {
    if (!canRenderGoldens) {
      markTestSkipped('fonts missing');
      return;
    }
    await setPhone(tester, h: 2000);
    SharedPreferences.setMockInitialValues({});
    final state = AppState(StudioStore());
    await state.load();
    await tester.pumpWidget(renderWrap(
        state,
        ProjectPage(
          project: _project(),
          debugAssets: const {
            'app-release.apk': 'https://github.com/mandoobai-dev/galaxygaming-studio/releases/download/studio-26/app-release.apk',
            'app-release.aab': 'https://github.com/mandoobai-dev/galaxygaming-studio/releases/download/studio-26/app-release.aab',
            'studio-source.zip': 'https://github.com/mandoobai-dev/galaxygaming-studio/releases/download/studio-26/studio-source.zip',
          },
          debugReleaseUrl:
              'https://github.com/mandoobai-dev/galaxygaming-studio/releases/tag/studio-26',
          debugPlayPackUrl:
              'https://github.com/mandoobai-dev/galaxygaming-studio-work/blob/main/play/README.md',
        )));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/video/project-build.png'));
  });
}
