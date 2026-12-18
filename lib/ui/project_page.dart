import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../blueprint.dart';
import '../engine.dart';
import '../stubs.dart';
import '../gate.dart';
import '../github.dart';
import '../kind.dart';
import '../manifest.dart';
import '../media.dart';
import '../model.dart';
import '../net.dart';
import '../security.dart';
import '../playpack.dart';
import '../publish.dart';
import '../report.dart';
import '../store.dart';
import '../voice.dart';
import 'onboarding_page.dart';
import '../theme.dart';
import 'code_viewer_page.dart';
import 'run_center_page.dart';
import '../l10n.dart';

class ProjectPage extends StatefulWidget {
  final Project project;

  /// للصور المرجعية فقط (تسجيل الفيديو): حالة تشغيل أو بناء بلا نداء مزوّد.
  /// لا تُستخدم في التطبيق نفسه.
  final bool debugRunning;
  final Map<String, String> debugAssets;
  final String debugReleaseUrl;
  final String debugPlayPackUrl;

  /// عدد لقطات البناء المعروضة في الصورة المرجعية — لا يُستخدم في التطبيق.
  final int debugShots;

  /// حالة بناء للصورة المرجعية فقط (مثل «يصلح الكود») — لا تُستخدم في التطبيق.
  final String debugPhase;
  final String debugMsg;

  /// القسم اللي بينفتح عليه المشروع لما نجي من مركز التشغيل.
  final String? initialDeptId;

  const ProjectPage({
    super.key,
    required this.project,
    this.initialDeptId,
    this.debugRunning = false,
    this.debugAssets = const {},
    this.debugReleaseUrl = '',
    this.debugPlayPackUrl = '',
    this.debugShots = 0,
    this.debugPhase = '',
    this.debugMsg = '',
  });

  @override
  State<ProjectPage> createState() => _ProjectPageState();
}

class _ProjectPageState extends State<ProjectPage>
    with WidgetsBindingObserver {
  late Project _p = widget.project;
  bool _running = false;
  bool _stopRequested = false;
  String? _runningDept;

  /// سطر تقدّم المحاولات لكل قسم جارٍ: من ننتظر، وإلى من انتقلنا ولماذا.
  final Map<String, String> _stageProgress = {};
  Map<String, ChangeKind> _changes = {};
  final Map<String, TextEditingController> _dirCtrls = {};
  late final TextEditingController _styleCtrl =
      TextEditingController(text: widget.project.styleSheet);
  final VoiceOutput _tts = VoiceOutput();

  /// قسم بينفتح عليه المشروع لما نجي من مركز التشغيل.
  final GlobalKey _focusKey = GlobalKey();
  final ScrollController _scroll = ScrollController();

  /// تبويب شاشة المشروع الداخلي: ٠ العمل، ١ النتيجة، ٢ السجل. عرض فقط.
  int _tab = 0;

  /// آخر بناء منشور — سطر واحد، والتفاصيل والتنزيل في مركز التشغيل.
  String _lastBuildLine = '';

  /// لقطات الشاشة اللي بناها سير العمل مع آخر نسخة: مصدر ملاحظات الجودة.
  List<MediaPart> _shotMedia = const [];
  int _shotCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.debugRunning) _running = true;
    if (widget.debugShots > 0) _shotCount = widget.debugShots;
    if (widget.debugPhase.isNotEmpty) {
      _buildPhase = widget.debugPhase;
      _buildMsg = widget.debugMsg;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusInitialDepartment();
      _loadLastBuild();
    });
    if (widget.debugAssets.isNotEmpty) {
      _buildPhase = 'done';
      _assets = Map<String, String>.from(widget.debugAssets);
      _releaseUrl = widget.debugReleaseUrl;
      _debugPlayPackUrl = widget.debugPlayPackUrl;
      _buildMsg = tr('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.');
    }
  }

  /// وقف الكلام إذا التطبيق راح للخلف أو وصل اتصال.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _tts.stop();
  }

  /// صفحة حزمة Play إذا انكتبت بالمستودع (ملف نصي جاهز للنسخ).
  String get _playPackUrl {
    final repo = AppScope.of(context).settings.github.repo;
    if (repo.isEmpty) return '';
    return 'https://github.com/$repo/blob/main/play/README.md';
  }

  /// حزمة الرفع بضغطة: تنزّل الحزمة والصور، وتكتب النصوص، وتضغط الكل في زيب
  /// واحد، ثم تفتح المشاركة. لا ترفع إلى Play — لا يوجد تكامل مع Play API.
  Future<void> _assemblePack() async {
    final app = AppScope.of(context);
    setState(() {
      _packBusy = true;
      _packMsg = '';
    });
    try {
      final slug = _p.repoSlug;
      final shots = <String, String>{
        for (final e in _assets.entries)
          if (e.key.toLowerCase().endsWith('.png')) e.key: e.value,
      };
      final aab = _assets.entries
          .where((e) => e.key.toLowerCase().endsWith('.aab'))
          .toList();
      final pack = buildPublishPack(
        _p,
        privateRepo: app.settings.github.privateRepo,
        releaseUrl: _releaseUrl,
      );
      final full = app.settings.github.workRepoEffective;
      final parts = full.split('/');
      final texts = playUploadFiles(
        slug: slug,
        name: _p.title,
        storeTextAr: pack.summaryAr,
        storeTextEn: pack.summaryEn,
        screenshots: shots.keys.toList(),
        aabUrl: aab.isEmpty ? '' : aab.first.value,
        releaseUrl: _releaseUrl,
        privacyUrl:
            parts.length == 2 ? privacyUrlFor(parts[0], parts[1], slug) : '',
      );
      final wanted = <String, String>{
        if (aab.isNotEmpty) aab.first.key: aab.first.value,
        ...shots,
      };
      final docs = await getApplicationDocumentsDirectory();
      final res = await assemblePlayPack(
        outDir: Directory('${docs.path}/play/$slug'),
        zipName: '$slug-play.zip',
        textFiles: texts,
        assetUrls: wanted,
        // أصول مستودع خاص تُنزَّل بتوكن المستخدم عبر API.
        token: app.settings.github.token,
      );
      if (!mounted) return;
      setState(() {
        _packMsg = res.failed.isEmpty
            ? tr('الحزمة جاهزة — ${res.files.length} ملف.')
            : tr('الحزمة جاهزة ناقصة — تعذّر تنزيل: ${res.failed.join(' · ')}');
      });
      await SharePlus.instance.share(
        ShareParams(files: [XFile(res.zipPath)], subject: _p.title),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _packMsg = tr('تعذّر تجهيز الحزمة: ${e}');
      });
    } finally {
      if (mounted) setState(() => _packBusy = false);
    }
  }

  /// تشخيص الفشل: يقرأ سجل البناء ويحدد ما انكسر بالعربية.
  Future<void> _analyseFailure() async {
    final app = AppScope.of(context);
    if (_buildLog.trim().isEmpty) return;
    setState(() {
      _analysing = true;
      _diagnosis = '';
    });
    try {
      final text = await StudioEngine(IoTransport()).analyseFailure(
          _buildLog, app.settings,
          fallbackOn: _p.fallbackOn);
      if (!mounted) return;
      setState(() => _diagnosis = text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _diagnosis =
          tr('تعذّر تحليل الفشل: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'));
    } finally {
      if (mounted) setState(() => _analysing = false);
    }
  }

  /// يحط التشخيص بتوجيه قسم البرمجة، حتى تُصلحه إعادة البناء القادمة.
  void _applyDiagnosis() {
    if (_diagnosis.trim().isEmpty) return;
    final next = _p.withDirection(
        // l10n:content
        'code', '${_p.directionFor('code')}\n\nصلّح هذا: ${_diagnosis.trim()}');
    setState(() => _p = next);
    _syncControllers();
    _persist();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('أُضيف التشخيص إلى توجيه قسم البرمجة.'))));
  }

  Future<void> _speak(String text) async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (app.settings.muted || !app.settings.voiceEnabled) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr('الصوت مكتوم. فعّله من صفحة المفاتيح ← الصوت.'))));
      return;
    }
    if (_tts.speaking) {
      await _tts.stop();
      return;
    }
    final err = await _tts.speak(text, isCode: looksLikeCode(text));
    if (err != null) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
    }
  }

  // حالة البناء على GitHub
  String _buildPhase = 'idle'; // idle | commit | queued | building | done | broken | failed | norun
  String _buildMsg = '';

  /// تنبيه مستودع العمل (اسم غير موجود، أو استُعمل الاسم الصحيح بدلًا منه).
  String _repoNotice = '';
  bool _blueprintBusy = false;
  String _buildLog = '';

  /// أصلحنا الكود مرة واحدة تلقائيًا بسبب dart analyze في هذا البناء؟
  int _autoFixPasses = 0;
  int _gateFixPasses = 0;
  /// توقيع آخر فشل — تكراره يعني أن الحلقة تدور لا أن الإصلاح يتقدّم.
  String _lastFailSignature = '';
  /// آخر كوميت كتبناه: محاولة بلا كوميت جديد ليست محاولة.
  String _lastCommitSha = '';
  Map<String, String> _assets = {};
  String _diagnosis = '';
  bool _analysing = false;
  String _releaseUrl = '';
  String _debugPlayPackUrl = '';
  bool _buildBusy = false;

  /// قفل التنقل أثناء البناء: مغادرة الشاشة كانت تُفقد حالة البناء الجارية
  /// (الحلقات تتوقف عند unmount). القفل أأمن من حفظ حالة كامل: لا انتقال
  /// لأي شاشة حتى ينتهي البناء، مع رسالة واضحة عند المحاولة. لا آلية
  /// إلغاء بناء على GitHub في التطبيق، فلا زر إلغاء وهمي.
  bool get _buildLocked =>
      _buildBusy ||
      _buildPhase == 'analyzing' ||
      _buildPhase == 'commit' ||
      _buildPhase == 'queued' ||
      _buildPhase == 'building';

  void _showBuildLocked() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('البناء جارٍ — انتظر حتى ينتهي حتى لا تضيع حالة البناء.'))));
  }
  String _lastGateMsg = '';
  bool _packBusy = false;
  String _packMsg = '';

  bool get _codeReady {
    final code = _p.stages.where((s) => s.deptId == 'code');
    return code.isNotEmpty && code.first.status == StageStatus.done;
  }

  /// سبب إيقاف البناء محسوبًا من الحالة الآن، لا مخزَّنًا من محاولة سابقة.
  /// اعتماد المخطط أو إدخال التوكن يزيل السبب فورًا، بلا إعادة تحميل الصفحة.
  String _blockReason(GitHubConfig gh) {
    if (!gh.ready) return tr('يلزم توكن ومستودع في «المفاتيح» أولًا.');
    if (gh.workRepoEffective.isEmpty) {
      return tr('لا يوجد مستودع عمل. أدخل اسم المستودع في «المفاتيح».');
    }
    if (_p.blueprint == null || !_p.blueprintApproved) {
      return tr('قبل البناء: اقترح المخطط واعتمده من بطاقة «المخطط» في هذه الصفحة — بطاقة واحدة تحدّد الشكل والشاشات.');
    }
    final pre = buildPreflight(_p);
    if (pre.isNotEmpty) return pre.join(' ');
    if (!_codeReady) return tr('يجب أن ينتهي قسم البرمجة أولًا');
    return '';
  }

  /// بعد أي تغيير في الحالة قد يرفع الإيقاف: لا نُبقي «فشل» قديمًا على الشاشة.
  void _clearBlocked() {
    if (_buildPhase == 'blocked' || _buildPhase == 'failed') {
      if (_buildPhase == 'blocked' || _buildMsg == _lastGateMsg) {
        _buildPhase = 'idle';
        _buildMsg = '';
      }
    }
  }

  /// بلاغ عن مخرج مولّد: ينحفظ على الجهاز، والتطبيق يقول بصراحة إنه ما بيرسله
  /// لأي خادم — لأنه ما في خادم. ويقدر يمسح المخرج نفسه من نفس النافذة.
  Future<void> _reportStage(StageRun stage) async {
    final note = TextEditingController();
    var reason = reportReasons.first;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kCard,
          title: Text(tr('بلّغ عن هذا المخرج'),
              style: TextStyle(fontSize: 15)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final r in reportReasons)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: r,
                    groupValue: reason,
                    onChanged: (v) => setLocal(() => reason = v ?? reason),
                    title: Text(r, style: const TextStyle(fontSize: 12.5)),
                  ),
                const SizedBox(height: 6),
                TextField(
                  controller: note,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                      labelText: tr('تفاصيل (اختياري)'), isDense: true),
                ),
                const SizedBox(height: 10),
                Text(
                  tr('يُحفظ البلاغ على هذا الهاتف فقط، ولا يرسله التطبيق إلى أي جهة — فلا يوجد خادم ولا جهة تستقبله. وإذا كان المخرج نفسه غير لائق، فامسحه من المشروع نفسه.'),
                  style: TextStyle(fontSize: 12, color: kDim, height: 1.5),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(tr('إلغاء'))),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(tr('سجّل البلاغ'))),
          ],
        ),
      ),
    );
    if (result != true) return;
    final record = ReportRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      projectId: _p.id,
      projectTitle: _p.title,
      deptId: stage.deptId,
      reason: reason,
      note: note.text.trim(),
      excerpt: ReportStore.excerptOf(stage.output),
      at: DateTime.now(),
    );
    await ReportStore().add(record);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('حُفظ البلاغ على هذا الهاتف، ولم يُرسل إلى أي جهة.'))));
  }

  Future<void> _runBuild({bool retry = false}) async {
    final app = AppScope.of(context);
    final gh = app.settings.github;
    // كل بناء يبدأ من زر صاحبه: إصلاح تلقائي واحد فقط لكل بناء.
    if (!retry) {
      _autoFixPasses = 0;
      _gateFixPasses = 0;
      _lastFailSignature = '';
      _lastCommitSha = '';
    }
    // كل إيقاف سببه حالة قابلة للتغيير: يُعرض محسوبًا لا مخزَّنًا، فيزول بزواله.
    final blocked = _blockReason(gh);
    if (blocked.isNotEmpty) {
      setState(() {
        _buildPhase = 'blocked';
        _buildMsg = '';
        _lastGateMsg = blocked;
        _buildLog = '';
      });
      return;
    }
    setState(() => _buildBusy = true);
    var workRepo = gh.workRepoEffective;
    final codeOutput =
        _p.stages.firstWhere((s) => s.deptId == 'code').output;
    final plan = planRepoFiles(codeOutput, _p.repoSlug,
        projectJson: _p.encode(), project: _p);
    // محتوى قالب مرفوض من المدقق: لا بناء ولا كتابة على GitHub، بل إصلاح
    // محدود وواضح — نقطة واحدة في كل محاولة، وبسقف محاولات البوابة نفسه.
    if (!plan.ok && flagshipForProject(_p)) {
      final firstIssue = plan.error.split('\n').first.trim();
      if (firstIssue.isNotEmpty && _gateFixPasses < gateFixMaxPasses) {
        _gateFixPasses++;
        setState(() {
          _buildBusy = true;
          _buildPhase = 'analyzing';
          _buildMsg = tr('محتوى اللعبة فيه نقطة مستحيلة، وأرسلتها إلى قسم البرمجة ليصلحها (المحاولة $_gateFixPasses من $gateFixMaxPasses): $firstIssue');
        });
        try {
          final fixed = await StudioEngine(IoTransport()).reviseWithNote(
              _p, app.settings, 'code', firstIssue,
              onCall: (kind, error) => app.noteCallResult(kind, error: error));
          await app.upsertProject(fixed);
          if (!mounted) return;
          setState(() => _p = fixed);
          await _runBuild(retry: true);
          return;
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _buildBusy = false;
            _buildPhase = 'failed';
            _buildMsg = tr('توقّف إصلاح محتوى اللعبة: ${redactSecrets('$e')}');
          });
          return;
        }
      }
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = tr('محتوى اللعبة مرفوض قبل البناء ولم يُصلح بعد $gateFixMaxPasses محاولات: ${plan.error} — أعد تشغيل قسم البرمجة أو عدّل الفكرة.');
      });
      return;
    }
    // لا بناء ناجح وفي وسطه شاشة فارغة: إما يُصلحها قسم البرمجة، أو نقولها صريحة.
    final designOut = _p.stages
        .firstWhere((s) => s.deptId == 'design', orElse: () => const StageRun(deptId: 'design'))
        .output;
    final stubs = checkCompleteness(plan.files,
        design: designOut,
        requireTheme: _p.blueprintApproved,
        arabicUi: _p.arabicUi,
        persistenceRequired: projectNeedsPersistence(_p),
        blueprintScreens: _p.blueprintApproved ? [for (final s in _p.blueprint?.screens ?? const []) s.name] : const []);
    if (stubs.isNotEmpty) {
      final note = stubRepairNote(stubs);
      if (note.trim().isNotEmpty && _gateFixPasses < gateFixMaxPasses) {
        _gateFixPasses++;
        setState(() {
          _buildBusy = true;
          _buildPhase = 'analyzing';
          _buildMsg = tr('وجدت مكانًا فارغًا في الشاشات، وأرسلته إلى قسم البرمجة ليصلحه (المحاولة $_gateFixPasses من $gateFixMaxPasses).');
        });
        try {
          final fixed = await StudioEngine(IoTransport()).reviseWithNote(
              _p, app.settings, 'code', note,
              onCall: (kind, error) => app.noteCallResult(kind, error: error));
          await app.upsertProject(fixed);
          if (!mounted) return;
          setState(() => _p = fixed);
          await _runBuild(retry: true);
          return;
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _buildBusy = false;
            _buildPhase = 'failed';
            _buildMsg = repairBlockedMessage(e, stubs);
          });
          return;
        }
      }
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = stubPlainMessage(stubs);
      });
      return;
    }
    // مستودع العمل لازم يكون خاص قبل أي كتابة، وإن كان الاسم غير موجود
    // على GitHub نقولها على الشاشة ونكتب على الاسم الصحيح.
    var repoNotice = '';
    try {
      final check = await GitHubClient(IoTransport(), gh.token)
          .resolveWorkRepo(workRepo, fallback: gh.derivedWorkRepo);
      workRepo = check.repo;
      repoNotice = check.notice;
      if (repoNotice.isNotEmpty) setState(() => _repoNotice = repoNotice);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = redactSecrets('$e');
        _buildBusy = false;
      });
      return;
    }
    if (!plan.ok) {
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = plan.error;
        _buildLog = '';
      });
      return;
    }

    setState(() {
      _buildBusy = true;
      _buildPhase = 'commit';
      _buildMsg = [
        if (repoNotice.isNotEmpty) repoNotice,
        tr('يُكتب الكود على $workRepo (خاص)…'),
      ].join('\n');
      _buildLog = '';
    });

    final client = GitHubClient(IoTransport(), gh.token);
    // كل الكتابة والبناء والإصدارات تصير بمستودع العمل الخاص
    final repo = workRepo;
    String sha;
    try {
      sha = await client.commitFiles(
        repo,
        plan.files,
        message: 'studio: ${_p.title} · ${DateTime.now().toIso8601String()}',
        // ملفات lib من تشغيل سابق تُمحى: لا يفشل بناء اليوم بسبب أمس.
        pruneUnder: 'games/${plan.slug}/lib/',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = tr('توقّفت الكتابة على GitHub: ${redactSecrets('$e')}');
      });
      return;
    }
    // كوميت مطابق للسابق = لا بناء جديد؛ لا نحسبها محاولة ولا ننتظر تشغيلًا.
    final noNewCommit = sha.isNotEmpty && sha == _lastCommitSha;
    _lastCommitSha = sha;
    if (!mounted) return;
    setState(() {
      _buildPhase = 'queued';
      _buildMsg = noNewCommit
          ? tr('لم يتغيّر الكود، فلم يُكتب كوميت جديد — لا بناء جديد ليُنتظر.')
          : tr('كُتب الكوميت. في انتظار ظهور التشغيل…');
    });

    if (noNewCommit) {
      // لا نعيد قراءة نفس الفشل كأنه محاولة جديدة.
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = tr('الإصلاح لم يغيّر الكود، فلم يُكتب كوميت جديد — ولن أقرأ نفس الفشل مرة أخرى كأنه محاولة جديدة.');
      });
      return;
    }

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
                tr('لم يُرجع GitHub أي تشغيل، وردّ بـ403/404 — غالبًا Actions معطّلة على الحساب أو المستودع. افتح Settings → Actions في GitHub وفعّلها.');
          });
          return;
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(seconds: 6));
      waited += 6;
      if (!mounted) return;
    }
    if (run == null) {
      // سير العمل مقيَّد بـpaths: كوميت بلا تغيير في مجلد المشروع لا يشغّله.
      // نشغّله يدويًّا بدلًا من التوقف عند «لا يوجد تشغيل».
      final wfName = plan.workflowPath.split('/').last;
      setState(() {
        _buildPhase = 'queued';
        _buildMsg = tr('لم يظهر تشغيل للكوميت — أشغّل سير العمل $wfName يدويًّا…');
      });
      // لقطة التشغيلات الموجودة قبل الإرسال: الجديد وحده من سير عمل
      // هذا المشروع يُعرض، لا أول تشغيل في المستودع أيًّا كان مشروعه.
      var knownIds = <int>{};
      try {
        knownIds = {
          for (final r in await client.runs(repo, branch: 'main')) r.id
        };
      } catch (_) {}
      var dispatched = false;
      try {
        await client.dispatchWorkflow(repo, wfName);
        dispatched = true;
      } catch (_) {}
      if (dispatched) {
        for (var i = 0; i < 15 && run == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 6));
          if (!mounted) return;
          try {
            final list = await client.runs(repo, branch: 'main');
            run = selectDispatchedRun(list,
                workflowPath: plan.workflowPath,
                knownIds: knownIds,
                sha: sha);
          } catch (_) {}
        }
      }
      if (run == null) {
        if (!mounted) return;
        setState(() {
          _buildBusy = false;
          _buildPhase = 'norun';
          _buildMsg = tr('لم يظهر أي تشغيل ولم أقدر أشغّل $wfName يدويًّا. تأكّد من تفعيل Actions على المستودع، ومن وجود الملف ${plan.workflowPath} على الفرع main.');
        });
        return;
      }
    }

    setState(() {
      _buildPhase = run!.status == 'queued' ? 'queued' : 'building';
      _buildMsg = run.status == 'queued'
          ? tr('التشغيل رقم ${run.runNumber} بالانتظار…')
          : tr('التشغيل رقم ${run.runNumber} يبني الآن…');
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
              ? tr('التشغيل رقم ${cur.runNumber} بالانتظار…')
              : tr('التشغيل رقم ${cur.runNumber} يبني الآن… (${ticks * 8} ث)');
        });
        continue;
      }
      if (cur.succeeded) {
        String? url;
        try {
          url = await client.releaseApkUrl(repo, plan.tagFor(cur.runNumber));
        } catch (_) {}
        var assets = <String, String>{};
        final tag = plan.tagFor(cur.runNumber);
        try {
          assets = await client.releaseAssets(repo, tag);
        } catch (_) {
          assets = {};
        }
        if (!mounted) return;
        final sizes = <String, int>{
          for (final e in assets.entries) e.key: 0,
        };
        // الحجم الحقيقي: نقرأه من الإصدار قبل ما نسلّم أي رابط.
        try {
          final real = await client.releaseAssetsWithSize(repo, tag);
          sizes.addAll(real);
        } catch (_) {}
        final gate = buildGateProblem(sizes);
        setState(() {
          _buildBusy = false;
          _buildPhase = gate == null ? 'done' : 'broken';
          _assets = assets;
          _releaseUrl = releasePageUrl(repo, tag);
          _buildMsg = gate ?? (url == null
              ? tr('نجح البناء، لكني لم أجد ملف APK في الإصدار. افتح التشغيل على GitHub.')
              : tr('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'));
        });
        // لقطات هذا البناء هي مادة مراجعة الجودة — نجيبها الآن، لا عند الطلب.
        final shots = await _fetchShots(client: client);
        if (!mounted) return;
        setState(() {
          _shotMedia = shots;
          _shotCount = shots.length;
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
        log = tr('تعذّر قراءة السجل: ${redactSecrets('$e')}');
      }
      // dart analyze رفض الكود قبل البناء: الأخطاء ترجع ملاحظة إصلاح لقسم
      // البرمجة، ونعيد البناء مرة واحدة — «حلّل الفشل» لكن قبل الفشل.
      final note = analyzeNoteFromLog(log);
      // نفس التوقيع مرتين = الحلقة تدور: نقول ما يتكرر بدل محاولة أخرى.
      final signature = failureSignature(note);
      final repeated = signature.isNotEmpty && signature == _lastFailSignature;
      _lastFailSignature = signature;
      if (note.isNotEmpty && repeated) {
        if (!mounted) return;
        setState(() {
          _buildBusy = false;
          _buildPhase = 'failed';
          _buildMsg = repeatedFailureMessage(note);
          _buildLog = buildLogForDisplay(log, secrets: app.settings.allSecrets);
        });
        return;
      }
      if (shouldAutoFixAgain(_autoFixPasses, note)) {
        _autoFixPasses++;
        if (!mounted) return;
        setState(() {
          _buildBusy = true;
          _buildPhase = 'analyzing';
          _buildMsg = tr(
              'dart analyze رفض الكود (المحاولة $_autoFixPasses من $autoFixMaxPasses) — أرسلت الأخطاء إلى قسم البرمجة ليصلحها، ثم أعيد البناء.');
          _buildLog = buildLogForDisplay(log, secrets: app.settings.allSecrets);
        });
        try {
          final fixed = await StudioEngine(IoTransport()).reviseWithNote(
              _p, app.settings, 'code', note,
              onCall: (kind, error) => app.noteCallResult(kind, error: error));
          await app.upsertProject(fixed);
          if (!mounted) return;
          setState(() => _p = fixed);
          await _runBuild(retry: true);
          return;
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _buildBusy = false;
            _buildPhase = 'failed';
            _buildMsg = tr('تعذّر الإصلاح التلقائي: ${redactSecrets('$e')}');
            _buildLog = buildLogForDisplay(log, secrets: app.settings.allSecrets);
          });
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _buildBusy = false;
        _buildPhase = 'failed';
        _buildMsg = note.isNotEmpty
            ? autoFixExhaustedMessage(note)
            : tr('التشغيل رقم ${cur!.runNumber} فشل (${cur.conclusion.isEmpty ? tr('بدون نتيجة') : cur.conclusion}).');
        _buildLog = buildLogForDisplay(log, secrets: app.settings.allSecrets);
      });
      return;
    }
    if (!mounted) return;
    // مهلة الانتظار ليست فشلًا ولا قفلًا أبديًا: البناء قد يكمل على
    // GitHub، والشاشة تُفتح من جديد ليتحقق هو أو يعيد المحاولة.
    setState(() {
      _buildBusy = false;
      _buildPhase = 'timeout';
      _buildMsg = tr('ما زال يبني بعد ١٢ دقيقة. افتح التشغيل على GitHub وانظر أين توقّف.');
    });
  }

  @override
  void dispose() {
    for (final c in _dirCtrls.values) {
      c.dispose();
    }
    _styleCtrl.dispose();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _tts.stop();
    super.dispose();
  }

  TextEditingController _dirCtrl(String deptId) => _dirCtrls.putIfAbsent(
      deptId, () => TextEditingController(text: _p.directionFor(deptId)));

  /// يزامن حقول التوجيه والأسلوب مع المشروع الحالي بعد استرجاع أو
  /// تصفير أو تشخيص أو عودة من شاشة أخرى، فلا يعرض الحقل نصًّا قديمًا
  /// يطغى على الأحدث عند أول حفظ.
  void _syncControllers() {
    for (final e in _dirCtrls.entries) {
      final want = _p.directionFor(e.key);
      if (e.value.text != want) e.value.text = want;
    }
    if (_styleCtrl.text != _p.styleSheet) _styleCtrl.text = _p.styleSheet;
  }

  /// أحدث نسخة محفوظة من هذا المشروع — الشاشات تحمل نسخًا، والأحدث
  /// في الحالة العامة هو المرجع عند العودة من شاشة أخرى.
  void _reloadLatest() {
    if (!mounted) return;
    final app = AppScope.of(context);
    for (final p in app.projects) {
      if (p.id == _p.id) {
        setState(() => _p = p);
        _syncControllers();
        return;
      }
    }
  }

  Future<void> _openRunCenter() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RunCenterPage(project: _p)));
    _reloadLatest();
  }

  /// تشغيل: كل الأقسام من البداية (force)، أو قسم واحد بس.
  Future<void> _run({String? only, bool force = false}) async {
    final app = AppScope.of(context);
    if (_running) return;
    // الفحص المسبق يخصّ تشغيل الجودة **وحدها**: حين تُشغّل الأقسام كلها
    // فهي تعمل بالترتيب وتُنتج مخرجاتها، فلا معنى لسؤال «ماذا ينقص؟» قبلها.
    final runsQualityAlone = only == 'quality';
    if (runsQualityAlone) {
      final issues = qualityPreflight(_p);
      if (issues.isNotEmpty) {
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: kCard,
            title: Text(tr('قبل قسم الجودة'), style: TextStyle(fontSize: 15)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('في نواقص تجعل مخرج الجودة عامًّا:'),
                    style: TextStyle(fontSize: 12.5, color: kDim)),
                const SizedBox(height: 8),
                for (final i in issues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('• $i',
                        style: const TextStyle(fontSize: 12.5, height: 1.5)),
                  ),
                const SizedBox(height: 6),
                Text(tr('يمكنك المتابعة، لكن اعلم أن الخطة لن تكون قائمة على أساس كامل.'),
                    style: TextStyle(fontSize: 12, color: kAmber, height: 1.5)),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(tr('رجوع'))),
              FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(tr('متابعة'))),
            ],
          ),
        );
        if (go != true) return;
        if (!mounted) return;
      }
    }
    final before = {for (final s in _p.stages) s.deptId: s.output};
    setState(() {
      _running = true;
      _stopRequested = false;
      _runningDept = only;
      _stageProgress.clear();
      if (only == null) _changes = {};
    });
    // نثبّت مكان القسم الذي بدأ التشغيل: أثناء الجولة يتغيّر ارتفاع البطاقة
    // (سطر الحالة والمخرج)، وفتح لوحة المفاتيح أو إغلاقها يغيّر مقاس النافذة،
    // فيبدو العرض كأنه «يصعد» قليلًا مع كل ضغطة. نحفظ الإزاحة ونعيدها.
    final pinnedOffset = _scroll.hasClients ? _scroll.offset : null;
    void keepViewport() {
      if (pinnedOffset == null || !mounted || !_scroll.hasClients) return;
      final want = pinnedOffset.clamp(0.0, _scroll.position.maxScrollExtent);
      if ((_scroll.offset - want).abs() > 0.5) _scroll.jumpTo(want);
    }

    final engine = StudioEngine(IoTransport());
    var out = _p;
    try {
      out = await engine.run(_p, app.settings, only: only, force: force,
          shouldStop: () => _stopRequested,
          onUpdate: (p) {
        out = p;
        if (!mounted) return;
        setState(() => _p = p);
        WidgetsBinding.instance.addPostFrameCallback((_) => keepViewport());
      }, onCall: (kind, error) {
        app.noteCallResult(kind, error: error);
      }, onProgress: (deptId, message) {
        if (!mounted) return;
        setState(() => _stageProgress[deptId] = message);
      });
    } catch (e) {
      // استثناء أثناء التشغيل لا يترك الشاشة «جارية» للأبد.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr(
                'توقّف التشغيل: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'))));
      }
    } finally {
      await app.upsertProject(out);
      if (mounted) {
        setState(() {
          _p = out;
          _running = false;
          _runningDept = null;
          _stageProgress.clear();
          _changes = {
            for (final s in out.stages)
              if (only == null || s.deptId == only)
                s.deptId: changeBetween(before[s.deptId] ?? '', s.output),
          };
        });
        _syncControllers();
        WidgetsBinding.instance.addPostFrameCallback((_) => keepViewport());
      }
    }
  }

  /// يرفع ملفات من الجوال لقسم معيّن (أو 'shared' للمشترك).
  Future<void> _addFiles(String deptId) async {
    final messenger = ScaffoldMessenger.of(context);
    List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tr('تعذّر فتح الملفات: ${redactSecrets('$e')}'))));
      return;
    }
    if (picked.isEmpty) return;
    var added = 0;
    var refused = 0;
    var next = _p;
    for (final f in picked) {
      final bytes = await f.readAsBytes();
      if (bytes.isEmpty) continue;
      final kind = kindOf(f.name);
      if (!deptAcceptsKind(deptId, kind)) {
        refused++;
        continue;
      }
      final df = await importFile(
        projectId: _p.id,
        deptId: deptId,
        name: f.name,
        bytes: bytes,
      );
      next = next.withFile(df);
      added++;
    }
    if (mounted) setState(() => _p = next);
    await _persist();
    if (!mounted) return;
    final msg = added == 0
        ? tr('لم يُضَف شيء. هذا القسم يقبل: ${tr(deptAccepts[deptId] ?? 'ملفات')}')
        : (refused > 0
            ? tr('أُضيف $added، ورُفض $refused لأن نوعه لا يناسب هذا القسم.')
            : tr('أُضيف $added ملف.'));
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _removeFile(String fileId) async {
    final next = _p.withoutFile(fileId);
    if (mounted) setState(() => _p = next);
    await _persist();
  }

  void _setDirection(String deptId, String text) {
    final next = _p.withDirection(deptId, text);
    setState(() => _p = next);
  }

  /// قبل أي إعادة بناء كاملة: خطة مكتوبة وتكلفة بالطلبات، وبعدها يوافق أو يلغي.
  /// وقف بين الأقسام: ما نلغي طلبًا جارٍ (ما نقدر)، بس ما نبدأ اللي بعده.
  void _requestStop() {
    setState(() => _stopRequested = true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('سيتوقّف قبل القسم التالي — والطلب الجاري لا يُلغى.')),
    ));
  }

  /// القسم الجاي من المركز: ننزل لآخر الصفحة (الأقسام آخر شي)، وبعدها
  /// نثبّت القسم المطلوب بالشاشة. خطوتان لأن القائمة بتبني عناصرها بالتدريج.
  void _focusInitialDepartment() {
    if (widget.initialDeptId == null || !mounted) return;
    final target = _focusKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 250), alignment: 0.05);
      return;
    }
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final again = _focusKey.currentContext;
      if (again == null) return;
      Scrollable.ensureVisible(again,
          duration: const Duration(milliseconds: 250), alignment: 0.05);
    });
  }

  /// آخر بناء منشور لهذا المشروع: سطر واحد هنا، والتفاصيل في مركز التشغيل.
  Future<void> _loadLastBuild() async {
    if (!mounted) return;
    final gh = AppScope.of(context).settings.github;
    if (!gh.ready) return;
    LastBuild? last;
    try {
      last = await GitHubClient(IoTransport(), gh.token)
          .latestBuild(gh.workRepoEffective, _p.repoSlug);
    } catch (_) {
      last = null;
    }
    if (!mounted || last == null) return;
    final found = last;
    setState(() {
      final status = found.apkUrl.isEmpty ? tr('بلا ملف APK') : tr('الملف جاهز');
      _lastBuildLine = tr('آخر بناء: تشغيل ${found.run} · $status');
      if (_releaseUrl.isEmpty) _releaseUrl = found.releaseUrl;
      if (_assets.isEmpty) {
        _assets = {for (final k in found.sizes.keys) k: ''};
      }
    });
  }

  Future<bool> _confirmPlan() async {
    final app = AppScope.of(context);
    final steps = planFor(_p);
    final calls = plannedCalls(_p, app.settings);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: kCard,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('الخطة قبل البدء'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(tr('الطلبات المتوقعة: $calls — كل قسم له مزوّد جاهز يستهلك طلبًا واحدًا.'),
                style: const TextStyle(fontSize: 11.5, color: kDim)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final st in steps)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 3),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: switch (st.action) {
                                'new' => kAccent.withValues(alpha: 0.15),
                                'revise' => kGreen.withValues(alpha: 0.15),
                                _ => const Color(0xFF1B232C),
                              },
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              switch (st.action) {
                                'new' => tr('جديد'),
                                'revise' => tr('تعديل'),
                                _ => tr('بدون تغيير'),
                              },
                              style: const TextStyle(fontSize: 12, color: kDim),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(tr(st.deptName),
                                    style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600)),
                                Text(st.detail,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: kDim,
                                        height: 1.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(tr('إلغاء')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(tr('ابدأ ($calls طلبات)')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  /// يقرأ لقطات آخر بناء من المستودع (٣ كحد أقصى). بلا مستودع أو بلا صور → فارغ.
  Future<List<MediaPart>> _fetchShots({GitHubClient? client}) async {
    final app = AppScope.of(context);
    final gh = app.settings.github;
    if (!gh.ready) return const [];
    final repo = gh.workRepoEffective;
    if (repo.isEmpty) return const [];
    try {
      final c = client ?? GitHubClient(IoTransport(), gh.token);
      final paths = await c.shotPaths(repo, _p.repoSlug);
      final out = <MediaPart>[];
      for (final path in paths.take(3)) {
        final m = await c.shotMedia(repo, path);
        if (m != null) out.add(m);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// جولة مراجعة: الجودة تكتب ملاحظات لكل قسم، وكل قسم يعدّل على ملاحظاته.
  Future<void> _runReview() async {
    final app = AppScope.of(context);
    if (_running) return;
    setState(() {
      _running = true;
      _stopRequested = false;
      _runningDept = 'quality';
      _changes = {};
    });
    var out = _p;
    try {
      // الجودة تكتب من الصورة: نجيب لقطات آخر بناء قبل ما نبدأ.
      var shots = _shotMedia;
      if (shots.isEmpty) shots = await _fetchShots();
      if (!mounted) return;
      setState(() {
        _shotMedia = shots;
        _shotCount = shots.length;
      });
      final engine = StudioEngine(IoTransport());
      out = await engine.runReview(_p, app.settings,
          shots: shots,
          shouldStop: () => _stopRequested, onUpdate: (p) {
        out = p;
        if (mounted) setState(() => _p = p);
      }, onCall: (kind, error) {
        app.noteCallResult(kind, error: error);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr(
                'توقّفت المراجعة: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'))));
      }
    } finally {
      await app.upsertProject(out);
      if (mounted) {
        final round = out.reviews.isEmpty ? null : out.reviews.last;
        setState(() {
          _p = out;
          _running = false;
          _runningDept = null;
          _stageProgress.clear();
          if (round != null) {
            _changes = {
              for (final e in round.before.entries)
                e.key: changeBetween(e.value, round.after[e.key] ?? ''),
            };
          }
        });
        _syncControllers();
      }
    }
  }

  /// يحفظ المشروع (بياناته كاملة) بمستودعه: projects/<slug>.json
  /// ليستعيده على هاتف جديد بالتوكن نفسه.
  Future<void> _saveToGitHub() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final gh = app.settings.github;
    if (!gh.ready) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr('يلزم توكن ومستودع في «المفاتيح» أولًا.'))));
      return;
    }
    final slug = _p.repoSlug;
    try {
      final client = GitHubClient(IoTransport(), gh.token);
      // فحص الخصوصية قبل أي كتابة، كما في مسار البناء: مستودع عام = رفض
      // واضح ولا يُكتب شيء، وغير الموجود يُنشأ خاصًا أو يُصحَّح اسمه.
      final check = await client.resolveWorkRepo(gh.workRepoEffective,
          fallback: gh.derivedWorkRepo);
      await client.commitFiles(
        check.repo,
        {'projects/$slug.json': _p.encode()},
        message: 'project: $slug',
      );
      messenger.showSnackBar(SnackBar(
          content: Text(check.notice.isEmpty
              ? tr('تم الحفظ على GitHub: projects/$slug.json')
              : '${check.notice}\n${tr('تم الحفظ على GitHub: projects/$slug.json')}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr(
              'تعذّر الحفظ على GitHub: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'))));
    }
  }

  /// تغيير نوع المشروع: النوع يقود الأقسام والمطالبات ومعرّف الحزمة،
  /// فالمشروع القديم بلا نوع محفوظ يُقرأ لعبة، وهذا الزر يصحّحه.
  /// مفتاح الاحتياط لهذا المشروع: مطفأ = لا يُجرَّب أي مزوّد احتياطي.
  Future<void> _toggleFallback() async {
    final app = AppScope.of(context);
    final next = _p.withFallbackOn(!_p.fallbackOn);
    await app.upsertProject(next);
    if (!mounted) return;
    setState(() {
      _p = next;
      _clearBlocked();
    });
  }


  /// يقترح مخططًا بنداء واحد صغير، ويحفظه بلا اعتماد.
  Future<void> _suggestBlueprint() async {
    if (_blueprintBusy) return;
    // إعادة التوليد تستبدل المعتمد: تأكيد صريح قبل أن تطغى عليه.
    if (_p.blueprint != null && _p.blueprintApproved) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: kCard,
          title: Text(tr('أعد التوليد')),
          content: Text(
            tr('يوجد مخطط معتمد. إعادة التوليد تستبدله بمخطط جديد غير معتمد. هل تتابع؟'),
            style: const TextStyle(fontSize: 12.5, height: 1.6),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('إلغاء'))),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('متابعة'))),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    final app = AppScope.of(context);
    final gh = app.settings;
    final cfg = gh.providerFor('design');
    setState(() => _blueprintBusy = true);
    try {
      final b = await draftBlueprint(IoTransport(), cfg, _p,
          chain: gh.fallbackChain,
          wait: (d) => Future<void>.delayed(d));
      final next = _p.withBlueprint(b, approved: false);
      await app.upsertProject(next);
      if (!mounted) return;
      setState(() {
        _p = next;
        _clearBlocked();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(
              'تعذّر اقتراح المخطط: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'))));
    } finally {
      if (mounted) setState(() => _blueprintBusy = false);
    }
  }

  Future<void> _approveBlueprint(Blueprint b) async {
    if (_blueprintBusy) return;
    final app = AppScope.of(context);
    final next = _p.withBlueprint(b, approved: true);
    await app.upsertProject(next);
    if (!mounted) return;
    setState(() {
      _p = next;
      _clearBlocked();
    });
  }

  Future<void> _unapproveBlueprint() async {
    if (_blueprintBusy) return;
    final app = AppScope.of(context);
    final next = _p.withBlueprintApproved(false);
    await app.upsertProject(next);
    if (!mounted) return;
    setState(() => _p = next);
  }

  Future<void> _pickType() async {
    var sel = _p.type;
    final chosen = await showDialog<ProjectType>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kCard,
          title: Text(tr('نوع المشروع')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final t in ProjectType.values)
                    ChoiceChip(
                      label: Text(t.labelAr,
                          style: const TextStyle(fontSize: 12)),
                      selected: sel == t,
                      onSelected: (_) => setLocal(() => sel = t),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr('تغيير النوع يغيّر معرّف حزمة التطبيق، فيصير البناء تطبيقًا منفصلًا على الهاتف.'),
                style: const TextStyle(fontSize: 12, color: kDim, height: 1.5),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, sel), child: Text(tr('احفظ'))),
          ],
        ),
      ),
    );
    if (chosen == null || chosen == _p.type) return;
    final app = AppScope.of(context);
    final next = _p.withType(chosen);
    await app.upsertProject(next);
    if (!mounted) return;
    setState(() => _p = next);
  }

  Future<void> _persist() async {
    final app = AppScope.of(context);
    await app.upsertProject(_p);
  }

  Future<void> _restore(ProjectVersion v) async {
    final app = AppScope.of(context);
    final next = _p.restore(v);
    await app.upsertProject(next);
    if (!mounted) return;
    setState(() {
      _p = next;
      _changes = {
        for (final s in next.stages) s.deptId: ChangeKind.same,
      };
    });
    _syncControllers();
  }

  /// «أعِد من البداية» يمسح مخرجات الأقسام: تأكيد قبل المسح، لا بعده.
  Future<void> _reset() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text(tr('أعِد من البداية')),
        content: Text(
          tr('تُمسح مخرجات الأقسام الخمسة ويبدأ المشروع من جديد. تبقى الفكرة والمخطط والنسخ المحفوظة.'),
          style: const TextStyle(fontSize: 12.5, height: 1.6),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('أعِد من البداية')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final app = AppScope.of(context);
    final cleared = _p.cleared();
    await app.upsertProject(cleared);
    if (!mounted) return;
    setState(() => _p = cleared);
    _syncControllers();
  }

  /// مخرجات قسم البرمجة لتبويب الكود — قراءة فقط من حالة المشروع.
  String get _codeOutput {
    for (final stage in _p.stages) {
      if (stage.deptId == 'code') return stage.output;
    }
    return '';
  }

  void _openCodeViewer() {
    final output = _codeOutput;
    if (output.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CodeViewerPage(
        title: tr(departmentFor(_p.type, 'code')?.name ?? 'code'),
        output: output,
      ),
    ));
  }

  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final runningStage = _p.stages.where((s) => s.status == StageStatus.running);
    final currentName = runningStage.isEmpty
        ? null
        : departmentFor(_p.type, runningStage.first.deptId)?.name;

    return PopScope(
      canPop: !_buildLocked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showBuildLocked();
      },
      child: Scaffold(
      appBar: AppBar(
        // زر الرجوع معطّل بصريًا أثناء البناء، والرسالة عند محاولة الخروج.
        leading: _buildLocked
            ? IconButton(
                icon: const Icon(Icons.lock_outline_rounded),
                tooltip: tr('البناء جارٍ الآن'),
                onPressed: _showBuildLocked,
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
                child: Text(_p.title, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Tooltip(
              message: tr('تغيير نوع المشروع'),
              child: Semantics(
                button: true,
                label: tr('تغيير نوع المشروع'),
                child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _buildLocked ? null : _pickType,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: kAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(isEnglish ? _p.type.labelEn : _p.type.labelAr,
                      style: const TextStyle(fontSize: 12, color: kAccent)),
                ),
              ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: tr('الاحتياط يعمل بعد 429 أو انتهاء مهلة مزوّدك، ولا يغيّر إعداداته'),
              child: Semantics(
                button: true,
                label: tr('الاحتياط يعمل بعد 429 أو انتهاء مهلة مزوّدك، ولا يغيّر إعداداته'),
                child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _buildLocked ? null : _toggleFallback,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: (_p.fallbackOn ? kGreen : kDim).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                      _p.fallbackOn ? tr('احتياط') : tr('احتياط'),
                      style: TextStyle(
                          fontSize: 12,
                          color: _p.fallbackOn ? kGreen : kDim)),
                ),
              ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: tr('مركز التشغيل'),
            onPressed: _running || _buildLocked ? null : _openRunCenter,
            icon: const Icon(Icons.play_circle_outline_rounded),
          ),
          IconButton(
            tooltip: tr('احفظ المشروع على GitHub'),
            onPressed: _running || _buildLocked ? null : _saveToGitHub,
            icon: const Icon(Icons.cloud_upload_outlined),
          ),
          IconButton(
            tooltip: tr('أعِد من البداية'),
            onPressed: _running || _buildLocked ? null : _reset,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProjectActionBar(
            running: _running,
            stopRequested: _stopRequested,
            buildBusy: _buildBusy,
            codeReady: _codeReady,
            canBuild: _codeReady && _blockReason(app.settings.github).isEmpty,
            doneCount: _p.doneCount,
            total: _p.stages.length,
            onRun: () async {
              if (await _confirmPlan()) _run(force: true);
            },
            onStop: _requestStop,
            onBuild: _runBuild,
          ),
          PrivacyLine(),
        ],
      ),
      body: ListView(
        controller: _scroll,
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
                Text(tr('الفكرة'),
                    style: TextStyle(
                        fontSize: 12, color: kDim, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(_p.idea.isEmpty ? '—' : _p.idea,
                    style: const TextStyle(fontSize: 13, height: 1.7)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _ResultPreviewCard(
            phase: _buildPhase,
            hasAssets: _assets.isNotEmpty,
            codeReady: _codeReady,
            doneCount: _p.doneCount,
            total: _p.stages.length,
            onTap: () => setState(() => _tab = 1),
          ),
          const SizedBox(height: 12),
          _ProgressHeader(project: _p),
          const SizedBox(height: 12),
          _ProjectTabs(
            tab: _tab,
            codeAvailable: _codeOutput.isNotEmpty && !_buildLocked,
            onTab: (i) {
              if (_buildLocked) {
                _showBuildLocked();
                return;
              }
              setState(() => _tab = i);
            },
            onCode: _openCodeViewer,
          ),
          if (_buildLocked) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: kAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kAccent.withValues(alpha: 0.45)),
              ),
              child: Semantics(
                liveRegion: true,
                label: tr('البناء جارٍ الآن'),
                child: Row(children: [
                const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _buildMsg.isEmpty
                        ? tr('البناء جارٍ الآن')
                        : '${tr('البناء جارٍ الآن')} — $_buildMsg',
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ),
                const Icon(Icons.lock_outline_rounded, size: 16, color: kAccent),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_tab == 0) ...[
          _BlueprintCard(
            blueprint: _p.blueprint,
            approved: _p.blueprintApproved,
            busy: _blueprintBusy,
            onSuggest: _suggestBlueprint,
            onApprove: () {
              final b = _p.blueprint;
              if (b != null) _approveBlueprint(b);
            },
            onUnapprove: _unapproveBlueprint,
          ),
          const SizedBox(height: 12),
          _SharedCard(
            type: _p.type,
            styleCtrl: _styleCtrl,
            files: [
              for (final f in _p.files)
                if (f.deptId == 'shared') f
            ],
            busy: _running,
            onStyle: (t) {
              setState(() => _p = _p.withStyleSheet(t));
            },
            onStyleDone: _persist,
            onAdd: () => _addFiles('shared'),
            onRemove: _removeFile,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _running
                ? null
                : () async {
                    if (await _confirmPlan()) _run(force: true);
                  },
            icon: _running && _runningDept == null
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
            label: Text(
              _running && _runningDept == null
                  ? (currentName == null ? tr('قيد التشغيل…') : tr('قيد التشغيل: $currentName'))
                  : (_p.doneCount > 0
                      ? tr('أعد بناء الكل من البداية')
                      : tr(profileFor(_p.type).runAll)),
            ),
          ),
          if (_running) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _stopRequested ? null : _requestStop,
              icon: const Icon(Icons.stop_circle_outlined, size: 18),
              label: Text(
                _stopRequested ? tr('سيتوقّف بعد القسم الحالي…') : tr('وقف'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _running || _p.doneCount < 2 ? null : _runReview,
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: Text(
              _running && _runningDept == 'quality'
                  ? tr('المراجعة قيد التشغيل…')
                  : tr('مراجعة الأقسام (٥ طلبات كحد أقصى)'),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              _shotCount > 0
                  ? tr('المراجعة تقرأ ${numText(_shotCount)} لقطات من آخر بناء')
                  : tr('لا لقطات بعد — ابنِ مرة واحدة، فالمراجعة تكتب من شاشات البناء.'),
              style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5),
            ),
          ),
          const SizedBox(height: 8),
          _BudgetRow(
            items: {
              for (final d in departments)
                app.settings.providerFor(d.id).kind:
                    app.remainingToday(app.settings.providerFor(d.id).kind),
            },
          ),
          const SizedBox(height: 18),
          for (final stage in _p.stages) ...[
            KeyedSubtree(
              key: stage.deptId == widget.initialDeptId ? _focusKey : null,
              child: _StageCard(
              highlight: stage.deptId == widget.initialDeptId,
              stage: stage,
              dept: departmentFor(_p.type, stage.deptId),
              providerName: stage.providerName.isEmpty
                  ? providerShort(app.settings.providerFor(stage.deptId).kind)
                  : stage.providerName,
              change: _changes[stage.deptId],
              progress: _stageProgress[stage.deptId] ?? '',
              directionCtrl: _dirCtrl(stage.deptId),
              busy: _running,
              onDirection: (t) {
                _setDirection(stage.deptId, t);
              },
              onDirectionDone: _persist,
              onRunAlone: () => _run(only: stage.deptId),
              onRebuild: () async {
                if (await _confirmPlan()) _run(force: true);
              },
              onPlay: () => _speak(stage.output),
              files: _p.filesOwnedBy(stage.deptId),
              onAddFile: () => _addFiles(stage.deptId),
              onRemoveFile: _removeFile,
              onReport: () => _reportStage(stage),
            )),
            const SizedBox(height: 10),
          ],
          ],
          if (_tab == 1) ...[
          const SizedBox(height: 14),
          _BuildCard(
            diagnosis: _diagnosis,
            analysing: _analysing,
            onAnalyse: _analyseFailure,
            onUseDiagnosis: _applyDiagnosis,
            phase: _buildPhase,
            message: _buildMsg,
            lastBuild: _lastBuildLine,
            log: _buildLog,
            busy: _buildBusy,
            canBuild: _codeReady && _blockReason(app.settings.github).isEmpty,
            codeReady: _codeReady,
            blockReason: _blockReason(app.settings.github),
            repoReady: app.settings.github.ready,
            repoName: app.settings.github.workRepoEffective,
            notice: _repoNotice,
            onBuild: _runBuild,
            onOpenRunCenter:
                _running || _buildLocked ? null : _openRunCenter,
          ),
          if (_buildPhase == 'done' && _assets.isNotEmpty) ...[
            const SizedBox(height: 12),
            _FilesCard(
              assets: _assets,
              releaseUrl: _releaseUrl,
              playPackUrl:
                  _debugPlayPackUrl.isNotEmpty ? _debugPlayPackUrl : _playPackUrl,
              packBusy: _packBusy,
              packMsg: _packMsg,
              onPack: _assemblePack,
            ),
          ],
          const SizedBox(height: 14),
          _PublishCard(
            arabic: _p.isArabicOutput,
            pack: buildPublishPack(
              _p,
              privateRepo: app.settings.github.privateRepo,
              repoUrl: app.settings.github.workRepoEffective.isEmpty
                  ? ''
                  : 'https://github.com/${app.settings.github.workRepoEffective}',
              releaseUrl: _releaseUrl,
            ),
          ),
          ],
          if (_tab == 2) ...[
            if (_p.manifest.isEmpty &&
                _p.reviews.isEmpty &&
                _p.versions.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                ),
                child: Text(
                  tr('لا سجل بعد — سيظهر هنا البيان المشترك وجولات المراجعة والنسخ المحفوظة.'),
                  style: TextStyle(fontSize: 12.5, color: kDim, height: 1.7),
                ),
              ),
          if (!_p.manifest.isEmpty) ...[
            const SizedBox(height: 14),
            _ManifestCard(manifest: _p.manifest),
          ],
          if (_p.reviews.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(tr('جولات المراجعة'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(tr('تكتب الجودة ملاحظات لكل قسم، ولا يعدّل كل قسم إلا على ملاحظاته هو. وتحت كل جولة: مخرج كل قسم قبل المراجعة وبعدها.'),
              style: TextStyle(fontSize: 12, color: kDim, height: 1.6),
            ),
            const SizedBox(height: 8),
            for (final r in _p.reviews.reversed) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.label,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    for (final base in departments) ...[
                      Builder(builder: (context) {
                        final d = departmentFor(_p.type, base.id) ?? base;
                        final notes = r.notes[d.id] ?? '';
                        final change = changeBetween(
                            r.before[d.id] ?? '', r.after[d.id] ?? '');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(tr(d.name),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _changeColor(change)
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(changeLabel(change),
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: _changeColor(change))),
                                  ),
                                ],
                              ),
                              if (notes.isNotEmpty)
                                Text(notes,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: kDim,
                                        height: 1.5)),
                              if (notes.isEmpty)
                                Text(tr('لم تصلها ملاحظات — لم تُمَسّ'),
                                    style: TextStyle(
                                        fontSize: 12, color: kDim)),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
          if (_p.versions.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(tr('النسخ المحفوظة'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(tr('تُحفظ هنا نسخة من كل إعادة بناء قبل أن تتغيّر — ارجع إلى أي نسخة إذا كانت التي بعدها أفضل.'),
              style: TextStyle(fontSize: 12, color: kDim, height: 1.6),
            ),
            const SizedBox(height: 8),
            for (final v in _p.versions.reversed) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kLine),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('${v.label} · ${v.outputs.length}/٥ أقسام'),
                        style:
                            const TextStyle(fontSize: 12, color: kDim),
                      ),
                    ),
                    TextButton(
                      onPressed: _running ? null : () => _restore(v),
                      child: Text(tr('استرجاع')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
          ],
        ],
      ),
      ),
    );
  }
}

class _StageCard extends StatefulWidget {
  final StageRun stage;
  final Department? dept;
  final String providerName;
  final ChangeKind? change;

  /// سطر تقدّم المحاولات أثناء التشغيل — فارغ إذا لا شيء يُقال.
  final String progress;
  final TextEditingController directionCtrl;
  final bool busy;
  final ValueChanged<String> onDirection;
  final VoidCallback onDirectionDone;
  final VoidCallback onRunAlone;
  final VoidCallback onRebuild;
  final List<DeptFile> files;
  final VoidCallback onPlay;
  final VoidCallback onAddFile;
  final ValueChanged<String> onRemoveFile;
  final VoidCallback? onReport;
  final bool highlight;
  const _StageCard({
    required this.stage,
    required this.dept,
    required this.providerName,
    required this.change,
    this.progress = '',
    required this.directionCtrl,
    required this.busy,
    required this.onDirection,
    required this.onDirectionDone,
    required this.onRunAlone,
    required this.onRebuild,
    required this.files,
    required this.onPlay,
    required this.onAddFile,
    required this.onRemoveFile,
    this.onReport,
    this.highlight = false,
  });

  @override
  State<_StageCard> createState() => _StageCardState();
}

class _StageCardState extends State<_StageCard> {
  // القسم المنتهي مطويّ حتى لا تطول الشاشة بالمخرجات، والجاري أو
  // المتوقّف أو المنتظر مفتوح لأنه موضع العمل الآن.
  late bool _expanded = widget.highlight ||
      widget.stage.status != StageStatus.done;
  bool _showOutput = false;

  StageRun get stage => widget.stage;
  Department? get dept => widget.dept;
  String get providerName => widget.providerName;
  ChangeKind? get change => widget.change;
  String get progress => widget.progress;
  TextEditingController get directionCtrl => widget.directionCtrl;
  bool get busy => widget.busy;
  ValueChanged<String> get onDirection => widget.onDirection;
  VoidCallback get onDirectionDone => widget.onDirectionDone;
  VoidCallback get onRunAlone => widget.onRunAlone;
  VoidCallback get onRebuild => widget.onRebuild;
  List<DeptFile> get files => widget.files;
  VoidCallback get onPlay => widget.onPlay;
  VoidCallback get onAddFile => widget.onAddFile;
  ValueChanged<String> get onRemoveFile => widget.onRemoveFile;
  VoidCallback? get onReport => widget.onReport;
  bool get highlight => widget.highlight;

  @override
  void didUpdateWidget(_StageCard old) {
    super.didUpdateWidget(old);
    if (stage.status == StageStatus.running ||
        stage.status == StageStatus.failed) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = dept;
    final (color, label) = switch (stage.status) {
      StageStatus.pending => (kDim, tr('بالانتظار')),
      StageStatus.running => (kAccent, tr('قيد التشغيل')),
      StageStatus.done => (kGreen, tr('انتهى')),
      StageStatus.failed => (kRed, tr('متوقّف')),
    };

    return Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: stage.status == StageStatus.failed
                ? kRed.withValues(alpha: 0.5)
                : highlight
                    ? kAccent.withValues(alpha: 0.7)
                    : kLine,
            width: highlight ? 1.6 : 1),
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
                child: Text(tr(d?.number ?? '·'),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(tr(d?.name ?? stage.deptId),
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
                          fontSize: 12,
                          color: color,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
              if (change != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _changeColor(change!).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(changeLabel(change!),
                      style: TextStyle(
                          fontSize: 12,
                          color: _changeColor(change!),
                          fontWeight: FontWeight.w600)),
                ),
              ],
              if (onReport != null && stage.output.trim().isNotEmpty) ...[
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 30, minHeight: 30),
                  tooltip: tr('بلّغ عن هذا المخرج'),
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_outlined, size: 16, color: kDim),
                ),
              ],
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints(minWidth: 34, minHeight: 34),
                tooltip: _expanded ? tr('طيّ القسم') : tr('فتح القسم'),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 22,
                    color: kDim),
              ),
            ],
          ),
          if (!_expanded && stage.output.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              stage.output.trim().split('\n').first,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: kDim, height: 1.6),
            ),
          ],
          if (_expanded) ...[
          if (stage.status != StageStatus.pending) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (stage.fallbackBy.isNotEmpty)
                  _Meta(text: tr('تم على ${stage.fallbackBy}'), ok: true)
                else
                  _Meta(text: tr('المزوّد: $providerName')),
                if (stage.demo)
                  _Meta(
                      text: tr(
                          'نسخة تجريبية — ${demoReasonText(AppScope.of(context).settings.demoReasonFor(stage.deptId))}'),
                      warn: true),
                if (stage.ms > 0)
                  _Meta(text: tr('${(stage.ms / 1000).toStringAsFixed(1)} ث')),
                // الرد المقطوع يُكمَل على أكثر من مرة — نقولها له بصراحة.
                if (stage.passes > 1)
                  _Meta(text: tr('اكتمل الرد في ${stage.passes} جولات')),
              ],
            ),
          ],
          if (stage.status == StageStatus.running &&
              progress.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: kAccent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(progress,
                    style: const TextStyle(
                        fontSize: 12.5, color: kAccent, height: 1.6)),
              ),
            ]),
          ],
          if (stage.status == StageStatus.failed) ...[
            const SizedBox(height: 10),
            Text(stage.error,
                style: const TextStyle(fontSize: 12.5, color: kRed, height: 1.6)),
            if (stage.errorRaw.trim().isNotEmpty)
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 6),
                  title: Text(tr('التفاصيل من المزوّد'),
                      style: TextStyle(fontSize: 12, color: kDim)),
                  children: [
                    SelectableText(
                        redactSecrets(stage.errorRaw,
                            secrets:
                                AppScope.of(context).settings.allSecrets),
                        style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF8A96A3),
                            height: 1.5)),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          _DirectionField(
            controller: directionCtrl,
            onChanged: onDirection,
            onDone: onDirectionDone,
            busy: busy,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onRunAlone,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                      stage.status == StageStatus.failed
                          ? tr('أعد تشغيل هذا القسم')
                          : tr('شغّل هذا القسم بمفرده'),
                      style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: busy ? null : onRebuild,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(tr('أعد بناء الكل'),
                      style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _FilesBlock(
            deptId: stage.deptId,
            files: files,
            busy: busy,
            onAdd: onAddFile,
            onRemove: onRemoveFile,
          ),
          if (stage.output.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (stage.deptId == 'code')
                  FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CodeViewerPage(
                          title: tr(d?.name ?? stage.deptId),
                          output: stage.output,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.code_rounded, size: 18),
                    label: Text(tr('عرض الكود')),
                  ),
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _showOutput = !_showOutput),
                  icon: Icon(
                      _showOutput
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18),
                  label: Text(
                      _showOutput ? tr('إخفاء المخرجات') : tr('عرض المخرجات')),
                ),
              ],
            ),
            if (_showOutput) ...[
            const SizedBox(height: 10),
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
                      textDirection: directionOf(stage.output),
                      style: const TextStyle(fontSize: 12.5, height: 1.75)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: onPlay,
                        icon: const Icon(Icons.volume_up_rounded, size: 16),
                        label: Text(tr('اقرأ')),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                              ClipboardData(text: stage.output));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(tr('نسخ'))));
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(tr('انسخ')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ],
          ],
          ],
        ],
      ),
    );
  }
}

Color _changeColor(ChangeKind k) => switch (k) {
      ChangeKind.fresh => kAccent,
      ChangeKind.same => kDim,
      ChangeKind.changed => kGreen,
      ChangeKind.failed => kRed,
    };

class _Meta extends StatelessWidget {
  final String text;
  final bool warn;

  /// سطر أخضر: المزوّد الاحتياطي هو من أنقذ القسم.
  final bool ok;
  const _Meta({required this.text, this.warn = false, this.ok = false});
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(
          fontSize: 11.5,
          color: warn
              ? kAmber
              : ok
                  ? kGreen
                  : kDim));
}


class _BuildCard extends StatelessWidget {
  final String diagnosis;
  final bool analysing;
  final VoidCallback onAnalyse;
  final VoidCallback onUseDiagnosis;
  final String phase;
  final String message;
  final String lastBuild;
  final String log;
  final bool busy;
  final bool canBuild;

  /// سبب الإيقاف الآن — يُعرض بلا تخزين، فيزول حين يزول سببه.
  final String blockReason;

  /// هل انتهى قسم البرمجة؟ يحدّد نص الزر حين يتوقف البناء.
  final bool codeReady;
  final bool repoReady;
  final String repoName;

  /// تنبيه مستودع العمل: يُعرض دائمًا حتى لا يضيع بين رسائل البناء.
  final String notice;
  final VoidCallback onBuild;

  /// فتح مركز التشغيل — مكان النتيجة والتنزيل.
  final VoidCallback? onOpenRunCenter;

  const _BuildCard({
    required this.diagnosis,
    required this.analysing,
    required this.onAnalyse,
    required this.onUseDiagnosis,
    required this.phase,
    required this.message,
    required this.lastBuild,
    required this.log,
    required this.busy,
    required this.canBuild,
    this.blockReason = '',
    this.codeReady = false,
    required this.repoReady,
    required this.repoName,
    this.notice = '',
    required this.onBuild,
    this.onOpenRunCenter,
  });

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (phase) {
      'commit' => (kAccent, tr('قيد الكتابة')),
      'queued' => (kAccent, tr('بالانتظار')),
      'building' => (kAccent, tr('قيد البناء')),
      'analyzing' => (kAccent, tr('يصلح الكود')),
      'done' => (kGreen, tr('انتهى')),
      'failed' => (kRed, tr('فشل')),
      'broken' => (kRed, tr('ناقص')),
      'timeout' => (kAmber, tr('ما زال يبني')),
      'blocked' => (kAmber, tr('بانتظار شرط')),
      'norun' => (kRed, tr('لا يوجد تشغيل')),
      _ => (kDim, tr('لم يبدأ')),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: phase == 'failed' || phase == 'norun' || phase == 'broken'
                ? kRed.withValues(alpha: 0.5)
                : kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('بناء APK على GitHub'),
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
                          fontSize: 12, color: color, fontWeight: FontWeight.w600)),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (repoReady)
            Text(tr('المستودع: $repoName'),
                style: const TextStyle(fontSize: 12, color: kDim))
          else if (phase != 'done')
            Text(tr('يلزم توكن ومستودع في «المفاتيح» أولًا.'),
                style: const TextStyle(fontSize: 12, color: kDim)),
          if (lastBuild.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(lastBuild, style: const TextStyle(fontSize: 12, color: kDim)),
          ],
          if (blockReason.isNotEmpty && phase != 'done') ...[
            const SizedBox(height: 8),
            Text(blockReason,
                style: const TextStyle(
                    fontSize: 12, color: kAmber, height: 1.6)),
          ],
          if (message.isNotEmpty && message != blockReason) ...[
            const SizedBox(height: 8),
            Text(message,
                style: TextStyle(
                    fontSize: 12,
                    color: phase == 'failed' || phase == 'norun' || phase == 'broken'
                        ? kRed
                        : kText,
                    height: 1.6)),
          ],
          if ((phase == 'failed' || phase == 'norun' || phase == 'broken') &&
              log.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: analysing ? null : onAnalyse,
                icon: analysing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.search_rounded, size: 18),
                label: Text(analysing
                    ? tr('جارٍ تحليل الفشل…')
                    : tr('حلّل الفشل بالعربية')),
              ),
            ),
            if (diagnosis.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(tr('التشخيص'),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(diagnosis,
                  style: const TextStyle(fontSize: 12, height: 1.6)),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onUseDiagnosis,
                  icon: const Icon(Icons.add_task_rounded, size: 16),
                  label: Text(tr('أضفه إلى توجيه قسم البرمجة')),
                ),
              ),
            ],
          ],
          if (notice.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(notice,
                style: const TextStyle(
                    fontSize: 11.5, color: kAmber, height: 1.6)),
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
                      fontSize: 11.5, height: 1.5, fontFamily: 'monospace')),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: log));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(tr('نُسخ السجل'))));
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(tr('انسخ السجل')),
            ),
          ],
          if (onOpenRunCenter != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onOpenRunCenter,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.play_circle_outline_rounded, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        tr('الذهاب إلى مركز التشغيل لمعاينة النتيجة والتحميل'),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: (!canBuild || busy) ? null : onBuild,
            icon: const Icon(Icons.cloud_upload_rounded, size: 18),
            label: Text(canBuild
                ? tr('ابنِ على GitHub')
                : codeReady
                    ? tr('البناء متوقف')
                    : tr('يجب أن ينتهي قسم البرمجة أولًا')),
          ),
        ],
      ),
    );
  }
}

/// ملفات قسم واحد: ما يُقبل، وما هو مرفوع فعلًا.
class _FilesBlock extends StatelessWidget {
  final String deptId;
  final List<DeptFile> files;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;
  const _FilesBlock({
    required this.deptId,
    required this.files,
    required this.busy,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final accepts = tr(deptAccepts[deptId] ?? 'ملفات');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.attach_file_rounded, size: 15, color: kDim),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                files.isEmpty ? tr('لا توجد ملفات — يقبل: $accepts') : tr('ملفات هذا القسم'),
                style: const TextStyle(fontSize: 11.5, color: kDim),
              ),
            ),
            TextButton.icon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(tr('أضف ملفًا'), style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        for (final f in files)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF0F151C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kLine),
              ),
              child: Row(
                children: [
                  Icon(
                    switch (f.kind) {
                      'image' => Icons.image_outlined,
                      'audio' => Icons.graphic_eq_rounded,
                      'zip' => Icons.folder_zip_outlined,
                      'text' => Icons.description_outlined,
                      _ => Icons.insert_drive_file_outlined,
                    },
                    size: 15,
                    color: kAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(f.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  Text(f.sizeLabel,
                      style: const TextStyle(fontSize: 12, color: kDim)),
                  IconButton(
                    onPressed: busy ? null : () => onRemove(f.id),
                    icon: const Icon(Icons.close_rounded, size: 15),
                    tooltip: tr('إزالة'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// ورقة الأسلوب والصورة المرجعية — مشتركين بين الأقسام اللي بتطلع شكل.
class _SharedCard extends StatelessWidget {
  final ProjectType type;
  final TextEditingController styleCtrl;
  final List<DeptFile> files;
  final bool busy;
  final ValueChanged<String> onStyle;
  final VoidCallback onStyleDone;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;
  const _SharedCard({
    required this.type,
    required this.styleCtrl,
    required this.files,
    required this.busy,
    required this.onStyle,
    required this.onStyleDone,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final empty = styleCtrl.text.trim().isEmpty && files.isEmpty;
    final profile = profileFor(type);
    // الأداة لا تُطلب منها ورقة أسلوب بلغة لعبة: تظهر كخانة اختيارية بهدوء،
    // والتطبيق يُطلب منه هوية واجهة لا ورقة أسلوب لعبة.
    final warnColor = type == ProjectType.tool ? kDim : kRed;
    final warnBg = type == ProjectType.tool
        ? const Color(0xFF141A21)
        : kRed.withValues(alpha: 0.08);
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
          Text(tr(profile.sheetTitle),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr(profile.sheetHelp),
            style: TextStyle(fontSize: 12, color: kDim, height: 1.5),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: styleCtrl,
            // أثناء التشغيل الحقل مقفل: تعديله حينها كان يضيع لأن
            // مخرجات الجولة تطغى على النسخة المعدَّلة.
            enabled: !busy,
            minLines: 2,
            maxLines: 6,
            onChanged: onStyle,
            onTapOutside: (_) => onStyleDone(),
            style: const TextStyle(fontSize: 12.5, height: 1.6),
            decoration: InputDecoration(
              labelText: tr(profile.sheetFieldLabel),
              hintText: tr(profile.sheetHint),
              isDense: true,
            ),
          ),
          const SizedBox(height: 6),
          _FilesBlock(
            deptId: 'shared',
            files: files,
            busy: busy,
            onAdd: onAdd,
            onRemove: onRemove,
          ),
          if (empty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: warnBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: warnColor.withValues(alpha: 0.3)),
              ),
              child: Text(tr(profile.sheetWarn),
                style: TextStyle(fontSize: 12, color: warnColor, height: 1.6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// خانة التوجيه + زر المايك: الكلام بينتحول نص على الجهاز، وبيبقى قابل للتعديل قبل الإرسال.
class _DirectionField extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;
  final bool busy;
  const _DirectionField({
    required this.controller,
    required this.onChanged,
    required this.onDone,
    required this.busy,
  });

  @override
  State<_DirectionField> createState() => _DirectionFieldState();
}

class _DirectionFieldState extends State<_DirectionField> {
  final VoiceInput _voice = VoiceInput();
  bool _listening = false;

  Future<void> _toggle() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      widget.onDone();
      return;
    }
    final ok = await _voice.init();
    if (!ok) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr('الجهاز لا يحتوي على محرّك تعرّف كلام مثبّت.'))));
      return;
    }
    setState(() => _listening = true);
    // النص الموجود قبل الاستماع ثابت: الإملاء يُكمله ولا يمسحه،
    // والنتائج الجزئية تستبدل الجزء المُملًى وحده.
    final base = widget.controller.text;
    await _voice.listen(
      onText: (text, finalResult) {
        if (!mounted) return;
        final merged = mergeDictation(base, text);
        widget.controller.text = merged;
        widget.controller.selection =
            TextSelection.collapsed(offset: merged.length);
        widget.onChanged(merged);
        if (finalResult) {
          setState(() => _listening = false);
          widget.onDone();
        }
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _listening = false);
        messenger.showSnackBar(SnackBar(content: Text(e)));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      // مقفل أثناء التشغيل حتى لا يضيع تعديل طغت عليه مخرجات الجولة.
      enabled: !widget.busy,
      minLines: 1,
      maxLines: 4,
      onChanged: widget.onChanged,
      onTapOutside: (_) => widget.onDone(),
      style: const TextStyle(fontSize: 12.5, height: 1.6),
      decoration: InputDecoration(
        labelText: tr('توجيهك لهذا القسم'),
        hintText: tr('اكتب أو تحدّث — يُحفظ وينتقل مع كل إعادة بناء'),
        isDense: true,
        suffixIcon: IconButton(
          onPressed: widget.busy ? null : _toggle,
          tooltip: _listening ? tr('وقّف التسجيل') : tr('تحدّث'),
          icon: Icon(
            _listening ? Icons.stop_circle_outlined : Icons.mic_none_rounded,
            color: _listening ? kRed : kDim,
          ),
        ),
      ),
    );
  }
}


/// ملفات هذا البناء: كل ملف بزر يفتحه على الجوال — بلا نسخ ولصق.
class _FilesCard extends StatelessWidget {
  final Map<String, String> assets;
  final String releaseUrl;
  final String playPackUrl;
  final bool packBusy;
  final String packMsg;
  final VoidCallback onPack;
  const _FilesCard({
    required this.assets,
    required this.releaseUrl,
    required this.playPackUrl,
    required this.packBusy,
    required this.packMsg,
    required this.onPack,
  });

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    if (url.isEmpty) return;
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(tr('تعذّر فتح الرابط: $url'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String, String)>[];
    for (final e in assets.entries) {
      final name = e.key.toLowerCase();
      if (name.endsWith('.apk')) {
        rows.add((tr('التطبيق (APK)'), tr('حمّل الملف وثبّته على هاتفك'), e.value));
      } else if (name.endsWith('.aab')) {
        rows.add((tr('حزمة Play (AAB)'), tr('هذا الملف يُرفع على Play Console'), e.value));
      } else if (name.endsWith('.zip')) {
        rows.add((tr('الكود المصدري'), tr('كل ملفات المشروع مضغوطة'), e.value));
      }
    }
    final shots = <(String, String)>[];
    for (final e in assets.entries) {
      if (e.key.toLowerCase().endsWith('.png')) shots.add((e.key, e.value));
    }
    if (releaseUrl.isNotEmpty) {
      rows.add((tr('صفحة الإصدار'), tr('كل الملفات مع سجل التغييرات'), releaseUrl));
    }
    if (playPackUrl.isNotEmpty) {
      rows.add((tr('حزمة رفع Play'), tr('الخطوات والنصوص المطلوبة'), playPackUrl));
    }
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
          Text(tr('ملفات هذا البناء'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr('كل ملف يُفتح على الهاتف مباشرة.'),
              style: TextStyle(fontSize: 12, color: kDim)),
          const SizedBox(height: 8),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.$1,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w600)),
                        Text(r.$2,
                            style:
                                const TextStyle(fontSize: 11.5, color: kDim)),
                      ],
                    ),
                  ),
                  // نفس مشكلة الثيم: أقل عرض لا نهائي داخل Row يكسر الزر.
                  ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 74, maxWidth: 110),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(74, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => _open(context, r.$3),
                      child: Text(tr('افتح'), style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          if (shots.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(tr('صور المتجر'),
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
                Text(tr('تُلتقط تلقائيًا مع كل بناء'),
                    style: const TextStyle(fontSize: 11.5, color: kDim)),
              ],
            ),
            const SizedBox(height: 4),
            for (final s in shots)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(s.$1,
                          style:
                              const TextStyle(fontSize: 11.5, color: kText)),
                    ),
                    // نفس مشكلة الثيم: أقل عرض لا نهائي داخل Row يكسر الزر.
                    ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 74, maxWidth: 110),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(74, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => _open(context, s.$2),
                        child:
                            Text(tr('افتح'), style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: packBusy ? null : onPack,
              icon: packBusy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 1.6))
                  : const Icon(Icons.inventory_2_rounded, size: 18),
              label: Text(packBusy
                  ? tr('أجهّز الحزمة…')
                  : tr('حزمة الرفع بضغطة')),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr('يجمع الحزمة والصور والنصوص في ملف ZIP واحد ويفتح المشاركة. لا يرفع إلى Play بنفسه.'),
            style: const TextStyle(fontSize: 11.5, color: kDim, height: 1.5),
          ),
          if (packMsg.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(packMsg,
                style: const TextStyle(fontSize: 12, color: kAccent, height: 1.5)),
          ],
        ],
      ),
    );
  }
}


/// كم طلب باقي اليوم لكل مزوّد — قبل ما يضغط «أعد بناء الكل» ويصرف بلا ما يدري.
class _BudgetRow extends StatelessWidget {
  final Map<ProviderKind, int?> items; // null = بلا سقف محدّد
  const _BudgetRow({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in items.entries)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (e.value != null && e.value! <= 3)
                  ? kRed.withValues(alpha: 0.12)
                  : const Color(0xFF0F151C),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: (e.value != null && e.value! <= 3)
                      ? kRed.withValues(alpha: 0.4)
                      : kLine),
            ),
            child: Text(
              e.value == null
                  ? tr('${providerShort(e.key)}: الكم المتبقي غير معروف')
                  : tr('${providerShort(e.key)}: باقي ${e.value} عند المزوّد'),
              style: TextStyle(
                fontSize: 11.5,
                color: (e.value != null && e.value! <= 3) ? kRed : kDim,
              ),
            ),
          ),
      ],
    );
  }
}


/// البيان المشترك: الخانات اللي كل قسم بيقرأها ويكتب فيها.
class _ManifestCard extends StatelessWidget {
  final ProjectManifest manifest;
  const _ManifestCard({required this.manifest});

  @override
  Widget build(BuildContext context) {
    final filled = [
      for (final s in ProjectManifest.slots)
        if (manifest[s].isNotEmpty) s
    ];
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
          Row(
            children: [
              Text(tr('البيان المشترك'),
                  style:
                      TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(tr('${filled.length}/${ProjectManifest.slots.length} خانة'),
                  style: const TextStyle(fontSize: 11.5, color: kDim)),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr('خانات ثابتة يقرأها كل قسم ويكتب في خانته وحدها، بدل تبادل نصوص طويلة.'),
            style: TextStyle(fontSize: 12, color: kDim, height: 1.5),
          ),
          const SizedBox(height: 8),
          for (final s in filled)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(ProjectManifest.slotLabels[s] ?? s),
                      style: const TextStyle(
                          fontSize: 12, color: kAccent, height: 1.4)),
                  Text(manifest[s],
                      style: const TextStyle(fontSize: 11.5, height: 1.6)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// بطاقة النشر: ملخّص عربي، ملخّص إنجليزي، ونص جاهز لفيسبوك.
/// لا تنشر شيئًا بنفسها: تنسخ أو تفتح ورقة المشاركة فيُختار التطبيق بيد المستخدم.
class _PublishCard extends StatelessWidget {
  final PublishPack pack;

  /// لغة المشروع الواحدة: تُعرض كتلة ملخّص واحدة فقط.
  final bool arabic;
  const _PublishCard({required this.pack, this.arabic = true});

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
          Row(
            children: [
              Text(tr('النشر'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(tr('٦ — من مخرجات الأقسام'),
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontSize: 11.5, color: kDim)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('ملخّص بلغة المشروع، ونص جاهز للنسخ إلى فيسبوك. ' 'التطبيق لا ينشر تلقائيًا ولا يقرأ التعليقات — أنت من ينشر.'),
            style: TextStyle(fontSize: 12, color: kDim, height: 1.5),
          ),
          const SizedBox(height: 10),
          // لغة واحدة للمشروع: كتلة ملخّص واحدة بلغة المشروع، لا لغتين.
          _publishBlock(tr('الملخّص'), arabic ? pack.summaryAr : pack.summaryEn),
          const SizedBox(height: 10),
          _publishBlock(tr('نص جاهز لفيسبوك'), pack.facebookPost),
          if (pack.accessNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(pack.accessNote,
                style: const TextStyle(
                    fontSize: 12, color: kAmber, height: 1.5)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: pack.facebookPost));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(tr('نُسخ نص فيسبوك إلى الحافظة.'))));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(tr('انسخ نص فيسبوك'),
                      style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await SharePlus.instance.share(
                      ShareParams(
                        text: pack.shareText,
                        subject: pack.titleAr,
                      ),
                    );
                  },
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: Text(tr('مشاركة'), style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _publishBlock(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 12, color: kAccent, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: kBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: kLine),
          ),
          child: SelectableText(
            body.trim().isEmpty ? tr('لا يوجد مخرج بعد.') : body,
            textDirection: directionOf(body),
            style: const TextStyle(fontSize: 11.5, height: 1.65),
          ),
        ),
      ],
    );
  }
}

/// بطاقة المخطط: شكل ثابت يُعتمد قبل أي كود.
class _BlueprintCard extends StatelessWidget {
  final Blueprint? blueprint;
  final bool approved;
  final bool busy;
  final VoidCallback onSuggest;
  final VoidCallback onApprove;
  final VoidCallback onUnapprove;
  const _BlueprintCard({
    required this.blueprint,
    required this.approved,
    required this.busy,
    required this.onSuggest,
    required this.onApprove,
    required this.onUnapprove,
  });

  @override
  Widget build(BuildContext context) {
    final b = blueprint;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: approved ? kGreen : kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('المخطط'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (approved ? kGreen : kAmber).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(approved ? tr('معتمد') : tr('بانتظار اعتمادك'),
                    style: TextStyle(fontSize: 11.5, color: approved ? kGreen : kAmber)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (b == null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('قبل أي كود: بطاقة صغيرة تحدّد الاسم والقالب والاتجاه والألوان والشاشات.'),
                    style: TextStyle(fontSize: 11.5, color: kDim, height: 1.6)),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: busy ? null : onSuggest,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: Text(busy ? tr('يُقترح…') : tr('اقترح مخططًا')),
                ),
              ],
            )
          else ...[
            Text(b.appName,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, height: 1.4)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _BlueprintChip(
                    icon: Icons.dashboard_customize_outlined,
                    label: '${tr('القالب')}: ${b.template}'),
                _BlueprintChip(
                    icon: Icons.swap_horiz_rounded,
                    label: '${tr('الاتجاه')}: ${b.direction}'),
                _BlueprintChip(
                    icon: Icons.rounded_corner_rounded,
                    label: '${tr('زوايا')} ${b.radius}'),
                _BlueprintChip(
                    icon: Icons.space_dashboard_outlined,
                    label: '${tr('تباعد')} ${b.spacing}'),
              ],
            ),
            if (b.fallback) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: kRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kRed.withValues(alpha: 0.4)),
                ),
                child: Text(
                  tr('هذا بديل مؤقت لم يُنتجه الموديل — ليس مخططًا حقيقيًّا، ولا يُعتمد. أعد التوليد حتى يرجع مخطط فعلي.'),
                  style: const TextStyle(fontSize: 12, color: kRed, height: 1.6),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(tr('الألوان'),
                style: TextStyle(
                    fontSize: 12, color: kDim, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final c in [b.primary, ...b.palette])
                  Semantics(
                    label: '${tr('لون')} $c',
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Color(int.parse(
                                'FF${c.replaceAll('#', '')}',
                                radix: 16)),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: kLine),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(c,
                              style: const TextStyle(
                                  fontSize: 11.5, color: kDim)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(tr('الشاشات'),
                style: TextStyle(
                    fontSize: 12, color: kDim, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (var i = 0; i < b.screens.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: kAccent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: kAccent.withValues(alpha: 0.6)),
                      ),
                      child: Text(numText(i + 1),
                          style: const TextStyle(
                              fontSize: 12,
                              color: kAccent,
                              fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.screens[i].name,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700)),
                          if (b.screens[i].purpose.isNotEmpty)
                            Text(b.screens[i].purpose,
                                style: TextStyle(
                                    fontSize: 12, color: kDim, height: 1.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (!approved)
                  FilledButton(
                      onPressed: b.fallback || busy ? null : onApprove,
                      child: Text(tr('اعتمد المخطط'))),
                // لا زر «عدّل» كاذب: التعديل الحقيقي قرار منتج لم يُحسم،
                // والزر يقول ما يفعله فعلًا — إلغاء الاعتماد.
                if (approved)
                  OutlinedButton(
                      onPressed: busy ? null : onUnapprove,
                      child: Text(tr('إلغاء الاعتماد'))),
                OutlinedButton(onPressed: busy ? null : onSuggest, child: Text(tr('أعد التوليد'))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}


/// رأس تقدّم قصير: خط مراحل الأقسام الخمسة وحالة كل قسم، بدل سطر
/// الترتيب الطويل. عرض فقط.
class _ProgressHeader extends StatelessWidget {
  final Project project;
  const _ProgressHeader({required this.project});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('تقدّم المشروع'),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              Text(
                tr('${numText(project.doneCount)}/${numText(project.stages.length)}'),
                style: const TextStyle(fontSize: 12, color: kDim),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < project.stages.length; i++) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: project.stages[i - 1].status == StageStatus.done
                          ? kGreen.withValues(alpha: 0.6)
                          : kLine,
                    ),
                  ),
                _StageDot(stage: project.stages[i]),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final stage in project.stages)
                Expanded(
                  child: Text(
                    tr(departmentFor(project.type, stage.deptId)?.name ??
                        stage.deptId),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: stage.status == StageStatus.done
                          ? kGreen
                          : stage.status == StageStatus.failed
                              ? kRed
                              : stage.status == StageStatus.running
                                  ? kAccent
                                  : kDim,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StageDot extends StatelessWidget {
  final StageRun stage;
  const _StageDot({required this.stage});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (stage.status) {
      StageStatus.done => (kGreen, Icons.check_rounded),
      StageStatus.running => (kAccent, Icons.play_arrow_rounded),
      StageStatus.failed => (kRed, Icons.error_outline_rounded),
      StageStatus.pending => (kDim, Icons.circle_outlined),
    };
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: stage.status == StageStatus.running
          ? Padding(
              padding: const EdgeInsets.all(7),
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(icon, size: 16, color: color),
    );
  }
}

/// شريط فعل ثابت أسفل شاشة المشروع: الفعل الرئيسي حسب السياق دائمًا
/// في متناول اليد. نفس الدوال الحالية، بلا منطق جديد.
class _ProjectActionBar extends StatelessWidget {
  final bool running;
  final bool stopRequested;
  final bool buildBusy;
  final bool codeReady;
  final bool canBuild;
  final int doneCount;
  final int total;
  final VoidCallback onRun;
  final VoidCallback onStop;
  final VoidCallback onBuild;
  const _ProjectActionBar({
    required this.running,
    required this.stopRequested,
    required this.buildBusy,
    required this.codeReady,
    required this.canBuild,
    required this.doneCount,
    required this.total,
    required this.onRun,
    required this.onStop,
    required this.onBuild,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xFF0E141B),
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: Row(
        children: [
          Text(
            tr('${numText(doneCount)}/${numText(total)}'),
            style: const TextStyle(fontSize: 13, color: kDim),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: running
                ? OutlinedButton.icon(
                    onPressed: stopRequested ? null : onStop,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: Text(stopRequested
                        ? tr('سيتوقّف بعد القسم الحالي…')
                        : tr('وقف')),
                  )
                : codeReady
                    ? FilledButton.icon(
                        onPressed: canBuild && !buildBusy ? onBuild : null,
                        icon: buildBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.rocket_launch_rounded),
                        label: Text(tr('ابنِ الآن')),
                      )
                    : FilledButton.icon(
                        onPressed: onRun,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(tr('شغّل الأقسام')),
                      ),
          ),
        ],
      ),
    );
  }
}


/// شريحة معلومة في بطاقة المخطط البصرية. عرض فقط.
class _BlueprintChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _BlueprintChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: kAccent),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

/// بطاقة معاينة النتيجة أعلى شاشة المشروع: حالة البناء بلمحة،
/// والنقر ينقل إلى تبويب النتيجة. عرض فقط، بلا منطق جديد.
class _ResultPreviewCard extends StatelessWidget {
  final String phase;
  final bool hasAssets;
  final bool codeReady;
  final int doneCount;
  final int total;
  final VoidCallback onTap;
  const _ResultPreviewCard({
    required this.phase,
    required this.hasAssets,
    required this.codeReady,
    required this.doneCount,
    required this.total,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final building =
        phase == 'commit' || phase == 'queued' || phase == 'building';
    final failed = phase == 'failed' || phase == 'broken' || phase == 'norun';
    final ready = phase == 'done' && hasAssets;
    final (icon, color, subtitle) = ready
        ? (
            Icons.android_rounded,
            kGreen,
            tr('ملف APK جاهز — افتح النتيجة للتنزيل والنشر')
          )
        : building
            ? (
                Icons.cloud_upload_outlined,
                kAccent,
                tr('البناء جارٍ على GitHub…')
              )
            : failed
                ? (
                    Icons.error_outline_rounded,
                    kRed,
                    tr('آخر بناء لم يكتمل — افتح النتيجة لمعرفة السبب')
                  )
                : codeReady
                    ? (
                        Icons.rocket_launch_rounded,
                        kAccent,
                        tr('الكود جاهز للبناء على GitHub')
                      )
                    : (
                        Icons.inventory_2_outlined,
                        kDim,
                        tr('ستظهر النتيجة هنا بعد اكتمال الأقسام والبناء')
                      );
    return Semantics(
      button: true,
      label: '${tr('النتيجة')}: $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: kCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: ready ? kGreen : (failed ? kRed : kLine)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: building
                    ? Padding(
                        padding: const EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: color),
                      )
                    : Icon(icon, size: 24, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('النتيجة'),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 12.5, color: kDim, height: 1.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(tr('${numText(doneCount)}/${numText(total)}'),
                  style: const TextStyle(fontSize: 12.5, color: kDim)),
              const Icon(Icons.chevron_right_rounded, color: kDim),
            ],
          ),
        ),
      ),
    );
  }
}

/// تبويبات شاشة المشروع الداخلية: العمل / الكود / النتيجة / السجل.
/// الكود يفتح عارض الكود المستقل؛ البقية تبدّل المحتوى المعروض فقط.
class _ProjectTabs extends StatelessWidget {
  final int tab;
  final bool codeAvailable;
  final ValueChanged<int> onTab;
  final VoidCallback onCode;
  const _ProjectTabs({
    required this.tab,
    required this.codeAvailable,
    required this.onTab,
    required this.onCode,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _tabButton(0, Icons.work_outline_rounded, tr('العمل')),
        const SizedBox(width: 6),
        Expanded(
          child: Semantics(
            button: true,
            enabled: codeAvailable,
            label: tr('عرض الكود'),
            child: _TabChip(
              icon: Icons.code_rounded,
              label: tr('الكود'),
              selected: false,
              enabled: codeAvailable,
              onTap: codeAvailable ? onCode : null,
            ),
          ),
        ),
        const SizedBox(width: 6),
        _tabButton(1, Icons.android_rounded, tr('النتيجة')),
        const SizedBox(width: 6),
        _tabButton(2, Icons.history_rounded, tr('السجل')),
      ],
    );
  }

  Widget _tabButton(int index, IconData icon, String label) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: tab == index,
        label: label,
        child: _TabChip(
          icon: icon,
          label: label,
          selected: tab == index,
          enabled: true,
          onTap: () => onTab(index),
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;
  const _TabChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? kDim.withValues(alpha: 0.45)
        : selected
            ? kAccent
            : kDim;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? kAccent.withValues(alpha: 0.16) : kCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? kAccent : kLine),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: color,
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}
