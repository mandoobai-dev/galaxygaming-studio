import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine.dart';
import '../github.dart';
import '../model.dart';
import '../net.dart';
import '../store.dart';
import '../theme.dart';

class ProjectPage extends StatefulWidget {
  final Project project;
  const ProjectPage({super.key, required this.project});

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage> {
  late Project _p = widget.project;
  bool _running = false;

  // حالة البناء على GitHub
  String _buildPhase = 'idle'; // idle | commit | queued | building | done | failed | norun
  String _buildMsg = '';
  String _buildLog = '';
  String _apkUrl = '';
  bool _buildBusy = false;

  bool get _canBuild {
    final code = _p.stages.where((s) => s.deptId == 'code');
    return code.isNotEmpty && code.first.status == StageStatus.done;
  }

  Future<void> _runBuild() async {
    final app = AppScope.of(context);
    final gh = app.settings.github;
    if (!gh.ready) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = 'ما في توكن أو مستودع — حطهم في المفاتيح أولاً.';
      });
      return;
    }
    final codeOutput =
        _p.stages.firstWhere((s) => s.deptId == 'code').output;
    final plan = planRepoFiles(codeOutput, slugFor(_p.title, _p.id));
    if (!plan.ok) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = plan.error;
        _buildLog = '';
      });
      return;
    }

    setState(() {
      _buildBusy = true;
      _buildPhase = 'commit';
      _buildMsg = 'بكتب الكود على ${gh.repo}…';
      _buildLog = '';
      _apkUrl = '';
    });

    final client = GitHubClient(IoTransport(), gh.token);
    final repo = '${gh.owner}/${gh.name}';
    String sha;
    try {
      sha = await client.commitFiles(
        repo,
        plan.files,
        message: 'studio: ${_p.title} · ${DateTime.now().toIso8601String()}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = 'الكتابة على GitHub وقفت: $e';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _buildPhase = 'queued';
      _buildMsg = 'انكتب الكوميت. بستنى التشغيل يطلع…';
    });

    // ننتظر تشغيل مرتبط بالكوميت نفسه
    RunInfo? run;
    var waited = 0;
    while (waited < 90) {
      try {
        final r = await client.runForCommit(repo,
            sha: sha, workflowPath: plan.workflowPath);
        if (r != null) {
          run = r;
          break;
        }
      } on ApiException catch (e) {
        if (e.message.contains('404') || e.message.contains('403')) {
          if (!mounted) return;
          setState(() {
            _buildBusy = false;
            _buildPhase = 'norun';
            _buildMsg =
                'GitHub ما رجّع أي تشغيل، وردّ بـ403/404 — غالباً Actions مقفولة على الحساب أو المستودع. افتح Settings → Actions عند GitHub وشغّلها.';
          });
          return;
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(seconds: 6));
      waited += 6;
      if (!mounted) return;
    }
    if (run == null) {
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'norun';
        _buildMsg =
            'انكتب الكوميت بس ما طلع تشغيل خلال ٩٠ ثانية. تأكد إن Actions مفعّلة على المستودع، وإن ملف .github/workflows/build-apk.yml موجود على الفرع main.';
      });
      return;
    }

    setState(() {
      _buildPhase = run!.status == 'queued' ? 'queued' : 'building';
      _buildMsg = run.status == 'queued'
          ? 'التشغيل رقم ${run.runNumber} بالانتظار…'
          : 'التشغيل رقم ${run.runNumber} يبني الآن…';
    });

    var ticks = 0;
    while (ticks < 90) {
      await Future<void>.delayed(const Duration(seconds: 8));
      ticks++;
      if (!mounted) return;
      RunInfo? cur;
      try {
        cur = await client.runById(repo, run.id);
      } catch (_) {}
      if (cur == null) continue;
      if (!cur.finished) {
        setState(() {
          _buildPhase = cur!.status == 'queued' ? 'queued' : 'building';
          _buildMsg = cur.status == 'queued'
              ? 'التشغيل رقم ${cur.runNumber} بالانتظار…'
              : 'التشغيل رقم ${cur.runNumber} يبني الآن… (${ticks * 8} ث)';
        });
        continue;
      }
      if (cur.succeeded) {
        String? url;
        try {
          url = await client.releaseApkUrl(repo, plan.tagFor(cur.runNumber));
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _buildBusy = false;
          _buildPhase = 'done';
          _apkUrl = url ?? '';
          _buildMsg = url == null
              ? 'البناء نجح، بس ما لقيت ملف APK بالإصدار. افتح التشغيل على GitHub.'
              : 'خلص — الـAPK جاهز.';
        });
        return;
      }
      // فشل: نجيب آخر أسطر السجل
      String log = '';
      try {
        final jobs = await client.jobs(repo, cur.id);
        final failed = jobs.where((j) => j.conclusion == 'failure').toList();
        final job = failed.isNotEmpty ? failed.first : (jobs.isNotEmpty ? jobs.first : null);
        if (job != null) log = await client.jobLog(repo, job.id);
      } catch (e) {
        log = 'ما قدرت أقرأ السجل: $e';
      }
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg =
            'التشغيل رقم ${cur!.runNumber} فشل (${cur.conclusion.isEmpty ? 'بلا نتيجة' : cur.conclusion}).';
        _buildLog = log.length > 2500 ? log.substring(log.length - 2500) : log;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _buildBusy = false;
      _buildPhase = 'building';
      _buildMsg = 'ما زال يبني بعد ١٢ دقيقة. ارجع افتح التشغيل على GitHub وشوف وين واقف.';
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _run() async {
    final app = AppScope.of(context);
    setState(() => _running = true);
    final engine = StudioEngine(IoTransport());
    final out = await engine.run(_p, app.settings, onUpdate: (p) {
      if (mounted) setState(() => _p = p);
    }, onCall: (kind, error) {
      app.recordCall(kind, error: error);
    });
    await app.upsertProject(out);
    if (!mounted) return;
    setState(() {
      _p = out;
      _running = false;
    });
  }

  Future<void> _reset() async {
    final app = AppScope.of(context);
    final cleared = _p.cleared();
    await app.upsertProject(cleared);
    if (!mounted) return;
    setState(() => _p = cleared);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final runningStage = _p.stages.where((s) => s.status == StageStatus.running);
    final currentName = runningStage.isEmpty
        ? null
        : departmentById(runningStage.first.deptId)?.name;

    return Scaffold(
      appBar: AppBar(
        title: Text(_p.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'أعد من الأول',
            onPressed: _running ? null : _reset,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('الفكرة',
                    style: TextStyle(
                        fontSize: 12, color: kDim, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(_p.idea.isEmpty ? '—' : _p.idea,
                    style: const TextStyle(fontSize: 13, height: 1.7)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _running || _p.finished ? null : _run,
            icon: _running
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_arrow_rounded),
            label: Text(
              _running
                  ? (currentName == null ? 'شغّال…' : 'شغّال: $currentName')
                  : (_p.finished
                      ? 'خلصت الخمسة'
                      : (_p.doneCount > 0 ? 'أكمل من حيث توقف' : 'شغّل الأقسام')),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'الترتيب ثابت: التصميم ← البرمجة ← الفن ← الصوت ← الجودة. كل قسم بياخذ مخرجات اللي قبله.',
            style: TextStyle(fontSize: 11, color: kDim.withValues(alpha: 0.9), height: 1.6),
          ),
          const SizedBox(height: 14),
          _BuildCard(
            phase: _buildPhase,
            message: _buildMsg,
            log: _buildLog,
            apkUrl: _apkUrl,
            busy: _buildBusy,
            canBuild: _canBuild,
            repoReady: app.settings.github.ready,
            repoName: app.settings.github.repo,
            onBuild: _runBuild,
          ),
          const SizedBox(height: 18),
          for (final stage in _p.stages) ...[
            _StageCard(
              stage: stage,
              dept: departmentById(stage.deptId),
              providerName: stage.providerName.isEmpty
                  ? providerShort(app.settings.providerFor(stage.deptId).kind)
                  : stage.providerName,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  final StageRun stage;
  final Department? dept;
  final String providerName;
  const _StageCard(
      {required this.stage, required this.dept, required this.providerName});

  @override
  Widget build(BuildContext context) {
    final d = dept;
    final (color, label) = switch (stage.status) {
      StageStatus.pending => (const Color(0xFF5B6673), 'بالانتظار'),
      StageStatus.running => (kAccent, 'شغّال'),
      StageStatus.done => (kGreen, 'خلص'),
      StageStatus.failed => (kRed, 'وقف'),
    };

    return Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: stage.status == StageStatus.failed
                ? kRed.withValues(alpha: 0.5)
                : kLine),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B232C),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(d?.number ?? '·',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(d?.name ?? stage.deptId,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (stage.status == StageStatus.running) ...[
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                          strokeWidth: 1.6, color: color),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(label,
                      style: TextStyle(
                          fontSize: 11,
                          color: color,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            ],
          ),
          if (stage.status != StageStatus.pending) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Meta(text: 'المزوّد: $providerName'),
                if (stage.demo) _Meta(text: 'بلا مفتاح · نسخة تجريبية', warn: true),
                if (stage.ms > 0)
                  _Meta(text: '${(stage.ms / 1000).toStringAsFixed(1)} ث'),
              ],
            ),
          ],
          if (stage.status == StageStatus.failed) ...[
            const SizedBox(height: 10),
            Text(stage.error,
                style: const TextStyle(fontSize: 12, color: kRed, height: 1.6)),
          ],
          if (stage.output.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F151C),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kLine),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(stage.output,
                      style: const TextStyle(fontSize: 12.5, height: 1.75)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: stage.output));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('اننسخ')));
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('انسخ'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final String text;
  final bool warn;
  const _Meta({required this.text, this.warn = false});
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(
          fontSize: 10.5, color: warn ? kAmber : const Color(0xFF5B6673)));
}


class _BuildCard extends StatelessWidget {
  final String phase;
  final String message;
  final String log;
  final String apkUrl;
  final bool busy;
  final bool canBuild;
  final bool repoReady;
  final String repoName;
  final VoidCallback onBuild;

  const _BuildCard({
    required this.phase,
    required this.message,
    required this.log,
    required this.apkUrl,
    required this.busy,
    required this.canBuild,
    required this.repoReady,
    required this.repoName,
    required this.onBuild,
  });

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (phase) {
      'commit' => (kAccent, 'يكتب الكود'),
      'queued' => (kAccent, 'بالانتظار'),
      'building' => (kAccent, 'يبني'),
      'done' => (kGreen, 'خلص'),
      'failed' => (kRed, 'فشل'),
      'norun' => (kRed, 'ما في تشغيل'),
      _ => (const Color(0xFF5B6673), 'ما بدأ'),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: phase == 'failed' || phase == 'norun'
                ? kRed.withValues(alpha: 0.5)
                : kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('بناء APK على GitHub',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (busy) ...[
                    SizedBox(
                      width: 10,
                      height: 10,
                      child:
                          CircularProgressIndicator(strokeWidth: 1.6, color: color),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(label,
                      style: TextStyle(
                          fontSize: 11, color: color, fontWeight: FontWeight.w600)),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            repoReady
                ? 'المستودع: $repoName'
                : 'ما في مستودع أو توكن — حطهم في «المفاتيح».',
            style: const TextStyle(fontSize: 11, color: kDim),
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(message,
                style: TextStyle(
                    fontSize: 12,
                    color: phase == 'failed' || phase == 'norun' ? kRed : kText,
                    height: 1.6)),
          ],
          if (log.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0F14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kLine),
              ),
              child: SelectableText(log,
                  style: const TextStyle(
                      fontSize: 10.5, height: 1.5, fontFamily: 'monospace')),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: log));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('اننسخ السجل')));
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('انسخ السجل'),
            ),
          ],
          if (apkUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F151C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kLine),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('رابط الـAPK',
                      style: TextStyle(fontSize: 11, color: kDim)),
                  const SizedBox(height: 4),
                  SelectableText(apkUrl,
                      style: const TextStyle(fontSize: 11.5, color: kAccent)),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: apkUrl));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('اننسخ الرابط')));
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('انسخ الرابط'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: (!canBuild || busy) ? null : onBuild,
            icon: const Icon(Icons.cloud_upload_rounded, size: 18),
            label: Text(canBuild ? 'ابنِ على GitHub' : 'لازم يخلص قسم البرمجة أولاً'),
          ),
        ],
      ),
    );
  }
}
