import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/gate.dart';
import 'package:game_studio/manifest.dart';
import 'package:game_studio/model.dart';

Project _p({String design = 'x', String code = 'y', String art = 'z',
    Map<String, String> manifest = const {}}) {
  return Project(
    id: 'p',
    title: 't',
    idea: 'i',
    createdAt: DateTime(2026, 12, 14),
    stages: [
      StageRun(
          deptId: 'design',
          status: design.isEmpty ? StageStatus.pending : StageStatus.done,
          output: design),
      StageRun(
          deptId: 'code',
          status: code.isEmpty ? StageStatus.pending : StageStatus.done,
          output: code),
      StageRun(
          deptId: 'art',
          status: art.isEmpty ? StageStatus.pending : StageStatus.done,
          output: art),
    ],
    manifest: ProjectManifest(manifest),
  );
}

void main() {
  test('بناء سليم يمر', () {
    expect(buildGateProblem({'app-release.apk': 59 * 1024 * 1024, 'app-release.aab': 40 * 1024 * 1024}), isNull);
  });

  test('بلا APK يتوقف برسالة واضحة', () {
    final p = buildGateProblem({'app-release.aab': 40 * 1024 * 1024});
    expect(p, isNotNull);
    expect(p, contains('APK'));
  });

  test('APK صغير جدًا يعتبر مكسورًا', () {
    final p = buildGateProblem({'app-release.apk': 200 * 1024});
    expect(p, isNotNull);
    expect(p, contains('كيلوبايت'));
  });

  test('الجودة ترفض مشروعًا بلا تصميم أو كود', () {
    final issues = qualityPreflight(_p(design: '', code: ''));
    expect(issues.length, greaterThanOrEqualTo(2));
    expect(issues.join(' '), contains('التصميم'));
    expect(issues.join(' '), contains('البرمجة'));
  });

  test('الجودة تقبل مشروعًا مكتملًا بخاناته', () {
    final issues = qualityPreflight(_p(
        manifest: {'idea': 'فكرة', 'loop': 'حلقة'}));
    expect(issues, isEmpty);
  });

  test('مشروع غير لعبة لا يشترط الفن', () {
    final issues = qualityPreflight(
        _p(art: '', manifest: {'idea': 'فكرة', 'loop': 'حلقة'}),
        isGame: false);
    expect(issues, isEmpty);
  });

  test('البناء يرفض بلا كود', () {
    expect(buildPreflight(_p(code: '')), isNotEmpty);
    expect(buildPreflight(_p()), isEmpty);
  });
}
