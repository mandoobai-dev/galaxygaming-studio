import 'package:flutter/material.dart';

import '../engine.dart';
import '../main.dart';
import '../model.dart';
import '../store.dart';
import '../theme.dart';
import 'library_page.dart';
import 'project_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final projects = app.projects;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        const Text('استوديو الألعاب',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text(
          'خمسة أقسام، أربعة مزوّدين، مشروع واحد يمشي بالترتيب.',
          style: TextStyle(fontSize: 13, color: kDim, height: 1.5),
        ),
        const SizedBox(height: 4),
        const Text(kBuildLine,
            style: TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => _newProject(context, app),
          icon: const Icon(Icons.add_rounded),
          label: const Text('مشروع جديد'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LibraryPage())),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('مكتبة الأصول وتراخيصها'),
        ),
        const SizedBox(height: 26),
        const _SectionTitle('الأقسام الخمسة'),
        const SizedBox(height: 10),
        for (final d in departments) ...[
          _DepartmentRow(dept: d, assigned: app.settings.assignment[d.id]),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 16),
        if (projects.isEmpty)
          const _EmptyProjects()
        else ...[
          const _SectionTitle('المشاريع'),
          const SizedBox(height: 10),
          for (final p in projects) ...[
            _ProjectCard(project: p),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Future<void> _newProject(BuildContext context, AppState app) async {
    final titleCtrl = TextEditingController();
    final ideaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('مشروع جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                  labelText: 'اسم اللعبة', hintText: 'مثال: برج الأرقام'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ideaCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'الفكرة',
                hintText: 'اكتب فكرتك بحريتك — جملة أو فقرة.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('أنشئ'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final project = Project.create(titleCtrl.text, ideaCtrl.text);
    await app.upsertProject(project);
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ProjectPage(project: project)));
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
  final ProviderKind? assigned;
  const _DepartmentRow({required this.dept, this.assigned});

  @override
  Widget build(BuildContext context) {
    final provider = assigned ?? dept.defaultProvider;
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
            child: Text(dept.number,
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
                      child: Text(dept.name,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                    _CapChip(cap: dept.capability),
                  ],
                ),
                const SizedBox(height: 6),
                Text(dept.note,
                    style:
                        const TextStyle(fontSize: 12, color: kDim, height: 1.5)),
                const SizedBox(height: 8),
                Text('المزوّد: ${providerLabel(provider)}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF5B6673))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CapChip extends StatelessWidget {
  final Capability cap;
  const _CapChip({required this.cap});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (cap) {
      Capability.works => (kGreen, 'يعمل'),
      Capability.partial => (kAmber, 'جزئي'),
      Capability.yours => (kRed, 'أنت'),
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
                Text('$done من $total',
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
        child: const Text(
          'ما في مشاريع بعد. اضغط «مشروع جديد»، اكتب فكرة لعبتك، وخلّي الأقسام الخمسة تشتغل عليها بالترتيب.\n\n'
          'بلا مفاتيح؟ كل قسم بيرجع نسخة تجريبية محلية عشان تشوف الشكل، وبتنكتب عليها «بلا مفتاح».',
          style: TextStyle(fontSize: 13, color: kDim, height: 1.7),
        ),
      );
}
