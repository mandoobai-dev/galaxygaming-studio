import 'package:flutter/material.dart';

import '../security.dart';
import '../l10n.dart';

import '../main.dart';
import '../model.dart';
import '../store.dart';
import '../theme.dart';
import 'project_page.dart';

/// أول ما يفتح التطبيق: ثلاث خطوات — اسم، فكرة، ابدأ.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _step = 0;
  ProjectType _type = ProjectType.game;
  final _title = TextEditingController();
  final _idea = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // نسمع للحقلين مباشرة، لا لحدث onChanged وحده: بعض لوحات المفاتيح
    // والملء التلقائي تُدخل النص في وحدة التحكم دون تشغيل onChanged،
    // فيبقى زر التأكيد معطّلًا والمستخدم يظن أن الزر لا يعمل.
    _title.addListener(_refresh);
    _idea.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _title.removeListener(_refresh);
    _idea.removeListener(_refresh);
    _title.dispose();
    _idea.dispose();
    super.dispose();
  }

  bool get _canNext => switch (_step) {
        0 => _title.text.trim().length >= 2,
        1 => _idea.text.trim().length >= 10,
        _ => true,
      };

  Future<void> _finish() async {
    if (_busy) return;
    final app = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final p = Project.create(_title.text, _idea.text, type: _type);
      await app.upsertProject(p);
      await app.markOnboarded();
      if (!mounted) return;
      // الرئيسية تحت المشروع في المكدّس: الرجوع من أول مشروع يعود
      // إليها، لا يخرج من التطبيق.
      final nav = Navigator.of(context);
      nav.pushReplacement(MaterialPageRoute(builder: (_) => Shell()));
      await nav.push(
          MaterialPageRoute(builder: (_) => ProjectPage(project: p)));
    } catch (e) {
      // أي خطأ هنا ما يخلّي الشاشة معلّقة: نرجّع الزر ونقول السبب.
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('تعذّر إنشاء المشروع: ${redactSecrets('$e')}'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          // لا نضيف ارتفاع الكيبورد هنا: Scaffold يقصّر الجسم بنفسه،
          // وإضافته مرة ثانية كانت تسحق منطقة المحتوى إلى الصفر.
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    Container(
                      width: i == _step ? 26 : 10,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= _step ? kAccent : kLine,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const Spacer(),
                  Text(tr('الخطوة ${_step + 1} من ٣'),
                      style: const TextStyle(fontSize: 11, color: kDim)),
                ],
              ),
              const SizedBox(height: 28),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
              if (_step == 0) ...[
                Text(
                    tr(switch (_type) {
                      ProjectType.game => tr('ما اسم اللعبة؟'),
                      ProjectType.app => tr('ما اسم التطبيق؟'),
                      ProjectType.tool => tr('ما اسم الأداة؟'),
                    }),
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(tr('اسم مؤقت، يمكنك تغييره لاحقًا.'),
                    style: TextStyle(fontSize: 12.5, color: kDim)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in ProjectType.values)
                      ChoiceChip(
                        label: Text(t.labelAr,
                            style: const TextStyle(fontSize: 12)),
                        selected: _type == t,
                        onSelected: (_) => setState(() => _type = t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  switch (_type) {
                    ProjectType.game =>
                      tr('لعبة: الأقسام الخمسة تعمل، وكل قسم يُسأل عن اللعب والفن والصوت.'),
                    ProjectType.app =>
                      tr('تطبيق: الأقسام الخمسة تعمل، وكل قسم يُسأل عن الشاشات والوظيفة لا عن اللعب.'),
                    ProjectType.tool =>
                      tr('أداة: الأقسام الخمسة تعمل، وكل قسم يُسأل عن المهمة الواحدة والدقة لا عن اللعب.'),
                  },
                  style: const TextStyle(fontSize: 11, color: kDim, height: 1.5),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _title,
                  decoration: InputDecoration(
                      hintText: tr('مثال: برج الأرقام'),
                      helperText: tr('حرفان على الأقل'),
                      isDense: true),
                ),
              ],
              if (_step == 1) ...[
                Text(tr(_type == ProjectType.game
                    ? tr('اكتب الفكرة في جملتين')
                    : tr('ما الذي يفعله هذا المنتج؟')),
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                    switch (_type) {
                      ProjectType.game => tr(
                          'ماذا يفعل اللاعب؟ وما الهدف؟ والباقي على الأقسام.'),
                      ProjectType.app => tr(
                          'ما الذي يفعله التطبيق لمن يستخدمه؟ والباقي على الأقسام.'),
                      ProjectType.tool => tr(
                          'أي مهمة تنجزها الأداة، وما مدخلاتها ومخرجاتها؟ والباقي على الأقسام.'),
                    },
                    style: TextStyle(fontSize: 12.5, color: kDim)),
                const SizedBox(height: 20),
                TextField(
                  controller: _idea,
                  minLines: 4,
                  maxLines: 8,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                      hintText: switch (_type) {
                        ProjectType.game =>
                          tr('لعبة قصيرة: جولة، ونقاط، وترقية.'),
                        ProjectType.app =>
                          tr('تطبيق يحفظ مصاريف الشهر ويعرض مجموعها.'),
                        ProjectType.tool =>
                          tr('أداة تحوّل الأرقام العربية إلى لاتينية بضغطة.'),
                      },
                      isDense: true),
                ),
              ],
              if (_step == 2) ...[
                Text(tr('جاهز'),
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _SummaryRow(label: tr('الاسم'), value: _title.text.trim()),
                const SizedBox(height: 8),
                _SummaryRow(label: tr('الفكرة'), value: _idea.text.trim()),
                const SizedBox(height: 16),
                Text(tr('بعد البدء: لكل قسم توجيهه وملفاته، وزر «أعد بناء الكل» يمرّ على الأقسام الخمسة بالترتيب — وكل قسم يُسأل بكلام نوع المشروع.'),
                  style: TextStyle(fontSize: 12, color: kDim, height: 1.6),
                ),
              ],
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _step = _step - 1),
                      child: Text(tr('السابق')),
                    ),
                  const Spacer(),
                  // الثيم يعطي الزر عرضًا لا نهائيًا (Size.fromHeight)، وهذا
                  // يكسره داخل Row فيختفي من الشاشة. هنا نحدّد عرضًا محدودًا.
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 132, maxWidth: 200),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(132, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                      onPressed: !_canNext || _busy
                          ? null
                          : () {
                              if (_step < 2) {
                                setState(() => _step = _step + 1);
                              } else {
                                _finish();
                              }
                            },
                      child: Text(_step < 2 ? tr('التالي') : tr('ابدأ')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10.5, color: kDim)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 13, height: 1.6)),
          ],
        ),
      );
}

/// السطر الثابت: كل شي على تلفونك.
class PrivacyLine extends StatelessWidget {
  const PrivacyLine({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: const Color(0xFF0D1319),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(tr('كل شيء يبقى على هاتفك — لا يخرج منه شيء إلا عندما ترسله أنت.'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10.5, color: Color(0xFF7C8896), height: 1.4),
        ),
      );
}
