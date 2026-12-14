import 'package:flutter/material.dart';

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
  final _title = TextEditingController();
  final _idea = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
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
    final app = AppScope.of(context);
    setState(() => _busy = true);
    final p = Project.create(_title.text, _idea.text);
    await app.upsertProject(p);
    await app.markOnboarded();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ProjectPage(project: p)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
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
                  Text('الخطوة ${_step + 1} من ٣',
                      style: const TextStyle(fontSize: 11, color: kDim)),
                ],
              ),
              const SizedBox(height: 28),
              if (_step == 0) ...[
                const Text('ما اسم اللعبة؟',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('اسم مؤقت، يمكنك تغييره لاحقًا.',
                    style: TextStyle(fontSize: 12.5, color: kDim)),
                const SizedBox(height: 20),
                TextField(
                  controller: _title,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      hintText: 'مثال: برج الأرقام', isDense: true),
                ),
              ],
              if (_step == 1) ...[
                const Text('اكتب الفكرة في جملتين',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text(
                    'ماذا يفعل اللاعب؟ وما الهدف؟ والباقي على الأقسام.',
                    style: TextStyle(fontSize: 12.5, color: kDim)),
                const SizedBox(height: 20),
                TextField(
                  controller: _idea,
                  autofocus: true,
                  minLines: 4,
                  maxLines: 8,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      hintText: 'لعبة قصيرة: جولة، ونقاط، وترقية.', isDense: true),
                ),
              ],
              if (_step == 2) ...[
                const Text('جاهز',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _SummaryRow(label: 'الاسم', value: _title.text.trim()),
                const SizedBox(height: 8),
                _SummaryRow(label: 'الفكرة', value: _idea.text.trim()),
                const SizedBox(height: 16),
                const Text(
                  'بعد البدء: لكل قسم توجيهه وملفاته، وزر «أعد بناء الكل» يمرّ على الأقسام الخمسة بالترتيب.',
                  style: TextStyle(fontSize: 12, color: kDim, height: 1.6),
                ),
              ],
              const Spacer(),
              Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _step = _step - 1),
                      child: const Text('السابق'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: !_canNext || _busy
                        ? null
                        : () {
                            if (_step < 2) {
                              setState(() => _step = _step + 1);
                            } else {
                              _finish();
                            }
                          },
                    child: Text(_step < 2 ? 'التالي' : 'ابدأ'),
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
        child: const Text(
          'كل شيء يبقى على هاتفك — لا يخرج منه شيء إلا عندما ترسله أنت.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10.5, color: Color(0xFF7C8896), height: 1.4),
        ),
      );
}
