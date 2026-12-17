import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import '../l10n.dart';

class LimitsPage extends StatelessWidget {
  /// داخل «عن الاستوديو» تُعرض بلا قائمة تمرير ولا عنوان مكرر.
  final bool embedded;
  const LimitsPage({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
        if (!embedded) ...[
        Text(tr('الحدود'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        SizedBox(height: 6),
        Text(tr('من يتولى ماذا، وما يفعله الوكيل فعلًا — مبني على العمل الفعلي لا على وعد.'),
          style: TextStyle(fontSize: 12.5, color: kDim, height: 1.7),
        ),
        SizedBox(height: 14),
        ],
        // Wrap لا Row: التسمية الإنجليزية أطول، وفيها تلتف بدل ما تفيض.
        Wrap(spacing: 14, runSpacing: 8, children: [
          _Legend(color: kGreen, text: tr('ما يفعله الوكيل')),
          _Legend(color: kAmber, text: tr('جزئي')),
          _Legend(color: kRed, text: tr('ما لا يفعله')),
        ]),
        SizedBox(height: 18),
        _LimitCard(
          title: tr('١ · التصميم'),
          color: kGreen,
          rows: [
            (tr('الوكيل'), tr('التصميم والكتابة والتخطيط — ولكل نوع كلامه: لعبة أو تطبيق أو أداة.')),
            (tr('أنت'), tr('الذوق النهائي والقرار في جودة المشروع.')),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: tr('٢ · البرمجة والتطوير'),
          color: kGreen,
          rows: [
            (tr('الوكيل'), tr('Flutter وKotlin، وهو أكثر الأقسام إثباتًا على مشاريعك.')),
            (tr('أنت'), tr('تحدد ما تريد تغييره.')),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: tr('٣ · الشكل والهوية'),
          color: kAmber,
          rows: [
            (tr('الوكيل'), tr('أصول CC0 جاهزة من Kenney و KayKit، والواجهات — ممتازة.')),
            (tr('لا يفعله الوكيل'), tr('الرسم من الصفر والأنيميشن المعقّد — ضعيف.')),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: tr('٤ · الصوت'),
          color: kAmber,
          rows: [
            (tr('الوكيل'), tr('مؤثرات وموسيقى CC0 من مصادر مجانية.')),
            (tr('لا يفعله الوكيل'), tr('موسيقى مخصصة على ذوقك.')),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: tr('٥ · الجودة والإنتاج والتسويق'),
          color: kAmber,
          rows: [
            (tr('مختبر جودة — أنت'), tr('تجرّب اللعبة وتلتقط الأخطاء وتتابع التقرير، ويسندك اختبار آلي وفريق مختبرين.')),
            (tr('مدير مشروع ومنتج — الوكيل'), tr('يوزّع العمل على الأقسام، ويتولّى الجدول والميزانية.')),
            (tr('مسوّق وجلب مستخدمين — أنت'), tr('الحملات، الظهور في المتجر، وإيراد الإعلانات والمشتريات.')),
            (tr('لا يفعله الوكيل'), tr('لا يوجد وكيل يجلب تنزيلات، وهذا بالضبط ما أبقى الأعمال السابقة على صفر تنزيل.')),
          ],
        ),
        SizedBox(height: 18),
        _FootNote(),
    ];
    if (embedded) {
      return Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: children,
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend({required this.color, required this.text});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 11.5, color: kDim)),
      ]);
}

class _LimitCard extends StatelessWidget {
  final String title;
  final Color color;
  final List<(String, String)> rows;
  const _LimitCard(
      {required this.title, required this.color, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
          for (final r in rows) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 118,
                  child: Text(r.$1,
                      style: const TextStyle(
                          fontSize: 11.5, color: kDim, height: 1.6)),
                ),
                Expanded(
                  child: Text(r.$2,
                      style: const TextStyle(fontSize: 12.5, height: 1.65)),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _FootNote extends StatelessWidget {
  const _FootNote();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF0F151C),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('هذه النسخة'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(
              tr('تعمل الأقسام الخمسة على مشروعك بالترتيب، وتُخرج وثيقة تصميم، وكود Flutter نصّيًّا، وخطة شكل وهوية، وخطة صوت، وخطة إنتاج وفحص ونص متجر — وكل قسم يُسأل بكلام نوع المشروع: لعبة أو تطبيق أو أداة.\n\n' 'بناء الـAPK يتم على GitHub Actions: تُدخل توكنًا ومستودعًا في «المفاتيح»، ويكتب التطبيق كود المشروع هناك ثم يعيد رابط التنزيل. ' 'البناء نفسه على GitHub، لا على الهاتف.\n\n' 'تبقى المفاتيح على هاتفك. وإذا كان قسم بدون مفتاح، يعيد نسخة تجريبية محلية مكتوبًا عليها «بلا مفتاح» لرؤية الشكل فقط.'),
              style: TextStyle(fontSize: 12, color: kDim, height: 1.75),
            ),
            SizedBox(height: 10),
            Text(buildLine(), style: TextStyle(fontSize: 12, color: kDim)),
          ],
        ),
      );
}
