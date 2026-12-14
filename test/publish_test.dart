import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/publish.dart';

Project _project() => Project(
      id: 'p1',
      title: 'حارس المدينة',
      idea: 'لعبة دفاع قصيرة عن حارس يحمي بوابة مدينة.',
      createdAt: DateTime(2026, 12, 14),
      stages: [
        const StageRun(
            deptId: 'design', status: StageStatus.done, output: 'وثيقة تصميم'),
        const StageRun(
            deptId: 'code', status: StageStatus.done, output: 'main.dart'),
        const StageRun(deptId: 'art', status: StageStatus.failed, output: ''),
        const StageRun(
          deptId: 'quality',
          status: StageStatus.done,
          output: 'نص صفحة المتجر بالعربية: لعبة دفاع سريعة.\n'
              'Store text: a fast tower-defense game for phones.\n'
              'جلب التنزيلات مسؤولية صاحب المشروع.',
        ),
      ],
    );

void main() {
  test('الملخّص العربي يذكر ما أُنجز وما لم يُنجز', () {
    final pack = buildPublishPack(_project(), privateRepo: true);
    expect(pack.summaryAr, contains('حارس المدينة'));
    expect(pack.summaryAr, contains('وثيقة التصميم'));
    expect(pack.summaryAr, contains('الاتجاه الفني'));
    expect(pack.builtItems.length, 3);
    expect(pack.missingItems, contains('الاتجاه الفني'));
  });

  test('نص فيسبوك جاهز ولا يدّعي نشرًا', () {
    final pack = buildPublishPack(_project(),
        privateRepo: true, repoUrl: 'https://github.com/o/r');
    expect(pack.facebookPost, contains('#لعبة'));
    expect(pack.facebookPost, contains('https://github.com/o/r'));
    expect(pack.facebookPost, contains('داخلية'));
    expect(pack.facebookPost.contains('جوجل بلاي'), isFalse);
  });

  test('المستودع الخاص يُقال بصراحة', () {
    final priv = buildPublishPack(_project(), privateRepo: true);
    expect(priv.accessNote, contains('خاص'));
    expect(priv.accessNote, contains('صلاحية'));
    final pub = buildPublishPack(_project(), privateRepo: false);
    expect(pub.accessNote, contains('عام'));
    expect(pub.facebookPost.contains('داخلية'), isFalse);
  });

  test('الملخّص الإنجليزي يفصل السطور اللاتينية ولا يترجم آليًا', () {
    final pack = buildPublishPack(_project(), privateRepo: false);
    expect(pack.summaryEn, contains('Store text'));
    expect(pack.summaryEn, contains('Built so far'));
  });

  test('مشروع بلا مخرجات لا ينكسر', () {
    final p = Project(
        id: 'p2',
        title: 'فارغ',
        idea: '',
        createdAt: DateTime(2026, 12, 14),
        stages: const [StageRun(deptId: 'design')]);
    final pack = buildPublishPack(p, privateRepo: false);
    expect(pack.summaryAr, contains('لا شيء بعد'));
    expect(pack.facebookPost, contains('#لعبة'));
  });
}
