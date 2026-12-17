import 'package:flutter/material.dart';

import '../l10n.dart';

import '../engine.dart';
import '../main.dart';
import '../model.dart';
import '../store.dart';
import '../theme.dart';
import 'package:flutter/services.dart';

import '../net.dart';
import '../update.dart';
import 'library_page.dart';
import 'project_page.dart';
import 'run_center_page.dart';


class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  final _idea = TextEditingController();
  String _query = '';

  @override
  void dispose() { _search.dispose(); _idea.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final q = _query.trim().toLowerCase();
    final projects = [
      for (final p in app.projects)
        if (q.isEmpty || p.title.toLowerCase().contains(q) || p.idea.toLowerCase().contains(q)) p
    ];
    final ready = departments.where((d) => app.settings.providerFor(d.id).usable).length;
    return Stack(children: [
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 96),
        children: [
          Text(tr('استوديو الألعاب'),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(tr('خمسة أقسام، وأربعة مزوّدين، ومشروع واحد يسير بالترتيب.'),
            style: const TextStyle(fontSize: 13, color: kDim, height: 1.5)),
          const SizedBox(height: 4),
          Text(buildLine(), style: const TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
          const _UpdateBanner(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
            child: Row(children: [
              const Icon(Icons.fact_check_outlined, size: 18, color: kAccent),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('جاهزية الاستوديو'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
              Text(tr('$ready من ${departments.length}'), style: const TextStyle(fontSize: 12, color: kDim)),
            ]),
          ),
          const SizedBox(height: 18),
          if (app.projects.isEmpty)
            _EmptyProjects(controller: _idea, onStart: () => _newProject(context, app, idea: _idea.text))
          else ...[
            _SectionTitle(tr('المشاريع')),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('ابحث في مشاريعك'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            if (projects.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(tr('لا مشروع يطابق البحث'), textAlign: TextAlign.center,
                    style: const TextStyle(color: kDim)))
            else
              for (final p in projects) ...[
                _ProjectCard(project: p, app: app),
                const SizedBox(height: 10),
              ],
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton.tonalIcon(
              onPressed: () => _openRunCenter(context, app),
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: Text(tr('مركز التشغيل')),
            )),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LibraryPage())),
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(tr('مكتبة الأصول وتراخيصها')),
            )),
          ]),
        ],
      ),
      PositionedDirectional(
        start: 16, end: 16, bottom: 14,
        child: FilledButton.icon(
          onPressed: () => _newProject(context, app),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('مشروع جديد')),
        ),
      ),
    ]);
  }

  void _openRunCenter(BuildContext context, AppState app) {
    if (app.projects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('لا يوجد مشروع بعد — أنشئ مشروعًا أولًا.'))));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RunCenterPage(project: app.projects.first)));
  }

  Future<void> _newProject(BuildContext context, AppState app, {String idea = ''}) async {
    final titleCtrl = TextEditingController();
    final ideaCtrl = TextEditingController(text: idea);
    var type = ProjectType.game;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text(tr('مشروع جديد')),
        content: StatefulBuilder(
          builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(spacing: 8, children: [
              for (final t in ProjectType.values)
                ChoiceChip(
                  label: Text(t.labelAr, style: const TextStyle(fontSize: 12)),
                  selected: type == t,
                  onSelected: (_) => setLocal(() => type = t),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: titleCtrl,
              decoration: InputDecoration(labelText: tr('اسم اللعبة'), hintText: tr('مثال: برج الأرقام'))),
            const SizedBox(height: 12),
            TextField(controller: ideaCtrl, minLines: 3, maxLines: 6,
              decoration: InputDecoration(labelText: tr('الفكرة'),
                hintText: tr('اكتب فكرتك بحريتك — جملة أو فقرة.'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: Text(tr('أنشئ')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final project = Project.create(titleCtrl.text, ideaCtrl.text, type: type);
      await app.upsertProject(project);
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProjectPage(project: project)));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('تعذّر إنشاء المشروع: $e'))));
    }
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700, color: kDim),
      );
}


class _ProjectCard extends StatelessWidget {
  final Project project;
  final AppState app;
  const _ProjectCard({required this.project, required this.app});

  Future<void> _rename(BuildContext context) async {
    final ctrl = TextEditingController(text: project.title);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: kCard,
      title: Text(tr('إعادة تسمية')),
      content: TextField(controller: ctrl, autofocus: true,
          decoration: InputDecoration(labelText: tr('اسم المشروع'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حفظ'))),
      ],
    ));
    if (ok != true || ctrl.text.trim().isEmpty) return;
    final j = project.toJson(); j['title'] = ctrl.text.trim();
    await app.upsertProject(Project.fromJson(j));
  }

  Future<void> _duplicate() async {
    final j = project.toJson();
    j['id'] = DateTime.now().microsecondsSinceEpoch.toString();
    j['title'] = '${project.title} · ${tr('نسخة')}';
    j['slug'] = '';
    j['created'] = DateTime.now().toIso8601String();
    await app.upsertProject(Project.fromJson(j));
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: kCard,
      title: Text(tr('هل تريد حذف هذا المشروع؟')),
      content: Text(tr('سيُحذف المشروع ومخرجاته من هذا الهاتف فقط. لا يتأثر ما بُني على GitHub.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف'))),
      ],
    ));
    if (ok != true) return;
    await app.deleteProject(project.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('حُذف المشروع'))));
  }

  @override
  Widget build(BuildContext context) {
    final total = project.stages.length;
    final done = project.doneCount;
    final failed = project.stages.any((s) => s.status == StageStatus.failed);
    final running = project.stages.any((s) => s.status == StageStatus.running);
    final status = failed ? tr('متوقف') : done == total && total > 0 ? tr('مكتمل') : (running || done > 0) ? tr('قيد العمل') : tr('لم يبدأ');
    final d = project.createdAt;
    final date = '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ProjectPage(project: project))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(project.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            Text(status, style: TextStyle(fontSize: 12,
                color: failed ? kRed : done == total ? kGreen : kDim)),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onSelected: (v) {
                if (v == 'open') {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProjectPage(project: project)));
                } else if (v == 'rename') { _rename(context); }
                else if (v == 'duplicate') { _duplicate(); }
                else if (v == 'delete') { _delete(context); }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'open', child: Text(tr('افتح'))),
                PopupMenuItem(value: 'rename', child: Text(tr('إعادة تسمية'))),
                PopupMenuItem(value: 'duplicate', child: Text(tr('نسخ المشروع'))),
                PopupMenuItem(value: 'delete', child: Text(tr('حذف المشروع'))),
              ],
            ),
          ]),
          if (project.idea.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(project.idea.trim(), maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: kDim, height: 1.5)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Text(project.type.labelAr, style: const TextStyle(fontSize: 11, color: kAccent)),
            const SizedBox(width: 10),
            Text('${tr('أُنشئ في')} $date', style: const TextStyle(fontSize: 11, color: kDim)),
            const Spacer(),
            Text(tr('$done من $total'), style: const TextStyle(fontSize: 12, color: kDim)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total, minHeight: 5,
              backgroundColor: const Color(0xFF1B232C),
              valueColor: AlwaysStoppedAnimation(done == total ? kGreen : kAccent),
            )),
        ]),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onStart;
  const _EmptyProjects({required this.controller, required this.onStart});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('لا توجد مشاريع بعد. اضغط «مشروع جديد»، واكتب فكرة مشروعك، ودع الأقسام الخمسة تعمل عليها بالترتيب.\n\nبلا مفاتيح: يُعيد كل قسم نسخة تجريبية محلية لرؤية الشكل، مكتوبًا عليها «بلا مفتاح».'),
            style: const TextStyle(fontSize: 13, color: kDim, height: 1.7)),
          const SizedBox(height: 14),
          TextField(controller: controller, minLines: 2, maxLines: 4,
              decoration: InputDecoration(hintText: tr('اكتب فكرة مشروعك'), isDense: true)),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: onStart,
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: Text(tr('ابدأ من فكرة'))),
        ]),
      );
}

/// بيقول له إذا في نسخة أحدث على GitHub — وبلا توكن، من المستودع العام.
class _UpdateBanner extends StatefulWidget {
  const _UpdateBanner();
  @override
  State<_UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<_UpdateBanner> {
  UpdateInfo? _info;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (kSkipUpdateCheck) return;
    final info = await checkForUpdate(IoTransport(),
        currentBuild: kCompiledBuild);
    if (!mounted) return;
    setState(() {
      _info = info;
      _checked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || _info == null) return const SizedBox.shrink();
    final i = _info!;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAccent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAccent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('في نسخة أحدث: ${i.tag}'),
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700, color: kAccent)),
          const SizedBox(height: 4),
          Text(tr('افتح الرابط وحمّل ملف APK الجديد بدل النسخة القديمة.'),
              style: TextStyle(fontSize: 11, color: kDim)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SelectableText(i.url,
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFF5B6673))),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 16, color: kDim),
                tooltip: tr('انسخ الرابط'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: i.url));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(tr('نسخ الرابط'))));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
