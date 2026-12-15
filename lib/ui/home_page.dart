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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final projects = app.projects;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Text(tr('استوديو الألعاب'),
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(tr('خمسة أقسام، وأربعة مزوّدين، ومشروع واحد يسير بالترتيب.'),
          style: TextStyle(fontSize: 13, color: kDim, height: 1.5),
        ),
        const SizedBox(height: 4),
        Text(buildLine(),
            style: TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
        const SizedBox(height: 10),
        const _UpdateBanner(),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => _newProject(context, app),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('مشروع جديد')),
        ),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          onPressed: () => _openRunCenter(context, app),
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: Text(tr('مركز التشغيل')),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LibraryPage())),
          icon: const Icon(Icons.inventory_2_outlined),
          label: Text(tr('مكتبة الأصول وتراخيصها')),
        ),
        const SizedBox(height: 26),
        _SectionTitle(tr('الأقسام الخمسة')),
        const SizedBox(height: 10),
        for (final d in departments) ...[
          _DepartmentRow(dept: d, cfg: app.settings.providerFor(d.id)),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 16),
        if (projects.isEmpty)
          const _EmptyProjects()
        else ...[
          _SectionTitle(tr('المشاريع')),
          const SizedBox(height: 10),
          for (final p in projects) ...[
            _ProjectCard(project: p),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  /// مركز التشغيل يفتح على أحدث مشروع — شاشة واحدة تشغّل كل شي وتبني الـAPK.
  void _openRunCenter(BuildContext context, AppState app) {
    if (app.projects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('لا يوجد مشروع بعد — أنشئ مشروعًا أولًا.'))));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RunCenterPage(project: app.projects.first)));
  }

  Future<void> _newProject(BuildContext context, AppState app) async {
    final titleCtrl = TextEditingController();
    final ideaCtrl = TextEditingController();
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
            Wrap(
              spacing: 8,
              children: [
                for (final t in ProjectType.values)
                  ChoiceChip(
                    label: Text(t.labelAr, style: const TextStyle(fontSize: 12)),
                    selected: type == t,
                    onSelected: (_) => setLocal(() => type = t),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                  labelText: tr('اسم اللعبة'), hintText: tr('مثال: برج الأرقام')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ideaCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: tr('الفكرة'),
                hintText: tr('اكتب فكرتك بحريتك — جملة أو فقرة.'),
              ),
            ),
          ],
        ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('إلغاء'))),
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
      final project =
          Project.create(titleCtrl.text, ideaCtrl.text, type: type);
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

class _DepartmentRow extends StatelessWidget {
  final Department dept;
  final ProviderConfig cfg;
  const _DepartmentRow({required this.dept, required this.cfg});

  @override
  Widget build(BuildContext context) {
    // لا نسمّي مزوّدًا لم يُضبط مفتاحه: القسم يعمل عندها بنسخة تجريبية محلية.
    final ready = cfg.usable;
    final providerLine = ready
        ? tr('المزوّد: ${cfg.displayName}')
        : tr('بلا مزوّد · نسخة تجريبية');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1B232C),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(tr(dept.number),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(tr(dept.name),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                    ready
                        ? _CapChip(cap: dept.capability)
                        : const _NeedsKeyChip(),
                  ],
                ),
                const SizedBox(height: 6),
                Text(tr(dept.note),
                    style:
                        const TextStyle(fontSize: 12, color: kDim, height: 1.5)),
                const SizedBox(height: 8),
                Text(providerLine,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شارة القسم حين لا يوجد مزوّد صالح: لا نقول «يعمل» بلا مفتاح.
class _NeedsKeyChip extends StatelessWidget {
  const _NeedsKeyChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: kRed.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kRed.withValues(alpha: 0.45)),
      ),
      child: Text(tr('يحتاج مفتاحًا'),
          style: const TextStyle(
              fontSize: 11, color: kRed, fontWeight: FontWeight.w600)),
    );
  }
}

class _CapChip extends StatelessWidget {
  final Capability cap;
  const _CapChip({required this.cap});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (cap) {
      Capability.works => (kGreen, tr('يعمل')),
      Capability.partial => (kAmber, tr('جزئي')),
      Capability.yours => (kRed, tr('أنت')),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final Project project;
  const _ProjectCard({required this.project});

  @override
  Widget build(BuildContext context) {
    final total = project.stages.length;
    final done = project.doneCount;
    final failed =
        project.stages.any((s) => s.status == StageStatus.failed);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ProjectPage(project: project))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(project.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Text(tr('$done من $total'),
                    style: TextStyle(
                        fontSize: 12,
                        color: failed
                            ? kRed
                            : (done == total ? kGreen : kDim))),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : done / total,
                minHeight: 5,
                backgroundColor: const Color(0xFF1B232C),
                valueColor: AlwaysStoppedAnimation(
                    done == total ? kGreen : kAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kLine),
        ),
        child: Text(
          tr('لا توجد مشاريع بعد. اضغط «مشروع جديد»، واكتب فكرة مشروعك، ودع الأقسام الخمسة تعمل عليها بالترتيب.\n\n' 'بلا مفاتيح: يُعيد كل قسم نسخة تجريبية محلية لرؤية الشكل، مكتوبًا عليها «بلا مفتاح».'),
          style: TextStyle(fontSize: 13, color: kDim, height: 1.7),
        ),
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
