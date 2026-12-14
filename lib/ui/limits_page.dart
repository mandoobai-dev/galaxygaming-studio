import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';

class LimitsPage extends StatelessWidget {
  const LimitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: const [
        Text('الحدود',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        SizedBox(height: 6),
        Text(
          'مين بيمسك شو، وشنو الوكيل بيعمله فعلاً — مبني على الشغل الفعلي، مش على وعد.',
          style: TextStyle(fontSize: 12.5, color: kDim, height: 1.7),
        ),
        SizedBox(height: 14),
        Row(children: [
          _Legend(color: kGreen, text: 'الوكيل بيعمله'),
          SizedBox(width: 14),
          _Legend(color: kAmber, text: 'جزئي'),
          SizedBox(width: 14),
          _Legend(color: kRed, text: 'ما بيعمله'),
        ]),
        SizedBox(height: 18),
        _LimitCard(
          title: '١ · تصميم اللعبة',
          color: kGreen,
          rows: [
            ('الوكيل', 'التصميم والاقتصاد والمراحل وشغل الحساب والكتابة.'),
            ('أنت', 'الذوق النهائي والقرار إذا اللعبة حلوة.'),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: '٢ · البرمجة والتطوير',
          color: kGreen,
          rows: [
            ('الوكيل', 'Flutter و Kotlin، وأقوى قسم — مثبّت على مشاريعك.'),
            ('أنت', 'تقول شو بدك يتغيّر.'),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: '٣ · الفن والرسومات',
          color: kAmber,
          rows: [
            ('الوكيل', 'أصول CC0 جاهزة من Kenney و KayKit، والواجهات — ممتازة.'),
            ('لا يعمل', 'الرسم من الصفر والأنيميشن المعقّد — ضعيف.'),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: '٤ · المؤثرات والموتيفات',
          color: kAmber,
          rows: [
            ('الوكيل', 'مؤثرات وموسيقى CC0 من مصادر مجانية.'),
            ('لا يعمل', 'موسيقى مخصصة على ذوقك.'),
          ],
        ),
        SizedBox(height: 10),
        _LimitCard(
          title: '٥ · الجودة والإنتاج والتسويق',
          color: kAmber,
          rows: [
            ('مختبر جودة — أنت', 'تجرّب اللعبة وتلتقط الأخطاء وتتابع التقرير. وراك اختبار آلي وفريق مختبرين.'),
            ('مدير مشروع ومنتج — الوكيل', 'بيشقّ الأقسام، وبيمسك الجدول والميزانية.'),
            ('مسوّق وجلب مستخدمين — أنت', 'الحملات، الظهور في المتجر، وإيراد الإعلانات والمشتريات.'),
            ('لا يعمل', 'ما في وكيل بيجيب تنزيلات — وهذا بالضبط اللي خلّى الأعمال السابقة على صفر تنزيل.'),
          ],
        ),
        SizedBox(height: 18),
        _FootNote(),
      ],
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
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هاي النسخة',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(
              'الأقسام الخمسة بتشتغل على مشروعك بالترتيب وبتطلّع وثيقة تصميم، كود Flutter نصّي، خطة فن وأصول، خطة صوت، وخطة إنتاج وفحص ونص متجر.\n\n'
              'بناء الـAPK بيصير على GitHub Actions: بتحط توكن ومستودع في «المفاتيح»، والتطبيق بيكتب كود اللعبة هناك وبيرجّعلك رابط التنزيل. '
              'البناء نفسه على GitHub، مش على التلفون.\n\n'
              'المفاتيح تبقى على تلفونك. إذا قسم بلا مفتاح، بيرجع نسخة تجريبية محلية مكتوب عليها «بلا مفتاح» عشان تشوف الشكل بس.',
              style: TextStyle(fontSize: 12, color: kDim, height: 1.75),
            ),
            SizedBox(height: 10),
            Text(kBuildLine, style: TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
          ],
        ),
      );
}
