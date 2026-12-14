import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_studio/report.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ReportRecord rec(String id) => ReportRecord(
        id: id,
        projectId: 'p1',
        projectTitle: 'حارس المدينة',
        deptId: 'art',
        reason: reportReasons.first,
        note: '',
        excerpt: 'مخرج',
        at: DateTime(2026, 12, 14, 10),
      );

  test('البلاغ ينحفظ على الجهاز ويرجع كامل', () async {
    final store = ReportStore();
    await store.add(rec('1'));
    final all = await store.load();
    expect(all.length, 1);
    expect(all.first.projectTitle, 'حارس المدينة');
    expect(all.first.reason, reportReasons.first);
  });

  test('بلاغان ينحفظان بالترتيب', () async {
    final store = ReportStore();
    await store.add(rec('1'));
    await store.add(rec('2'));
    final all = await store.load();
    expect(all.map((r) => r.id).toList(), ['1', '2']);
  });

  test('المسح يفرّغ السجل', () async {
    final store = ReportStore();
    await store.add(rec('1'));
    await store.clear();
    expect(await store.load(), isEmpty);
  });

  test('المقتطف لا يحفظ المخرج كله', () {
    final long = List.filled(200, 'كلمة').join(' ');
    final e = ReportStore.excerptOf(long, max: 50);
    expect(e.length, lessThanOrEqualTo(51));
    expect(e.endsWith('…'), isTrue);
  });

  test('سجل تالف لا يكسر التطبيق', () async {
    SharedPreferences.setMockInitialValues({'studio.reports.v1': 'not json'});
    expect(await ReportStore().load(), isEmpty);
  });
}
