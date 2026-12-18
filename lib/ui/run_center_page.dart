import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine.dart';
import '../stubs.dart';
import '../gate.dart';
import '../apk_to_phone.dart';
import '../github.dart';
import '../l10n.dart';
import '../model.dart';
import '../net.dart';
import '../security.dart';
import '../store.dart';
import '../theme.dart';
import 'onboarding_page.dart' show PrivacyLine;
import 'project_page.dart';
import 'settings_page.dart';

/// مركز التشغيل — شاشة واحدة: الفكرة الحالية في الأعلى، والأقسام الخمسة
/// تحتها بحالتها وموديلها، وزر واحد يشغّل كل شي، والنتيجة في الأسفل مع
/// رابط الـAPK وزر تنزيل. لا يغيّر شيئًا في المحرّك ولا في الأقسام: يستدعي
/// التشغيل والبناء نفسهما اللذين يستدعيهما التطبيق.
class RunCenterPage extends StatefulWidget {
  final Project project;

  /// للاختبار: نقل بديل للشبكة بدل الشبكة الحقيقية.
  final Transport? transport;

  /// للاختبار: المدة بين استعلامات البناء.
  final Duration poll;

  const RunCenterPage({
    super.key,
    required this.project,
    this.transport,
    this.poll = const Duration(seconds: 8),
  });

  @override
  State<RunCenterPage> createState() => _RunCenterPageState();
}

class _RunCenterPageState extends State<RunCenterPage> {
  late Project _p = widget.project;
  bool _running = false;
  bool _stopRequested = false;
  int _calls = 0;

  /// idle | off | commit | queued | building | done | broken | failed | norun
  String _buildPhase = 'idle';
  String _buildMsg = '';

  /// تنبيه مستودع العمل (اسم غير موجود، أو استُعمل الاسم الصحيح بدلًا منه).
  String _repoNotice = '';
  String _buildLog = '';
  String _apkUrl = '';
  bool _savingApk = false;
  String _releaseUrl = '';

  /// فشل من نوع إعداد (توكن/صلاحية/مستودع) — يعني الحل في صفحة المفاتيح.
  bool _needsSetup = false;

  /// الملف المعروض جاي من بناء سابق منشور، لا من جولة هذه الشاشة.
  /// حالة الجودة الحالية ما بتنطبق عليه — الكود قد يكون تغيّر بعده.
  bool _previousArtifact = false;

  Transport get _net => widget.transport ?? IoTransport();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadLastBuild());
  }

  /// آخر بناء منشور لهذا المشروع — حتى يفتح المركز على نتيجة موجودة
  /// بدل ما يقول «لم يُبنَ بعد» ويضطر يعيد التشغيل.
  Future<void> _loadLastBuild() async {
    if (!mounted) return;
    final gh = AppScope.of(context).settings.github;
    if (!gh.ready) return;
    if (_busy || _buildPhase != 'idle') return;
    LastBuild? last;
    try {
      last = await GitHubClient(_net, gh.token)
          .latestBuild(gh.workRepoEffective, _p.repoSlug);
    } catch (_) {
      last = null;
    }
    if (!mounted || last == null) return;
    if (_busy || _buildPhase != 'idle') return;
    final found = last;
    final gate = buildGateProblem(found.sizes);
    setState(() {
      _buildPhase = gate == null && found.apkUrl.isNotEmpty ? 'done' : 'broken';
      _apkUrl = gate == null ? found.apkUrl : '';
      _releaseUrl = found.releaseUrl;
      _previousArtifact = true;
      _buildMsg = gate ??
          (found.apkUrl.isEmpty
              ? tr('نجح البناء، لكني لم أجد ملف APK في الإصدار. افتح التشغيل على GitHub.')
              : tr('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'));
    });
  }

  /// فتح قسم معيّن في صفحة المشروع. أثناء تشغيل جارٍ ما بننقلك: صفحة المشروع
  /// بتحمل نسخة من المشروع، والتعديل هناك أثناء الجولة بيلخبط المخرجات.
  Future<void> _openDepartment(String deptId) async {
    if (_busy) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('التشغيل جارٍ — تفاصيل الأقسام تنفتح بعد أن ينتهي.')),
      ));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ProjectPage(project: _p, initialDeptId: deptId),
    ));
    _reloadLatest();
  }

  /// أحدث نسخة محفوظة من المشروع: تعديلات صفحة المشروع أو الإعدادات
  /// لا تطغى عليها نسخة المركز القديمة عند أول تشغيل أو بناء.
  void _reloadLatest() {
    if (!mounted) return;
    final app = AppScope.of(context);
    for (final p in app.projects) {
      if (p.id == _p.id) {
        setState(() => _p = p);
        return;
      }
    }
  }

  bool get _building =>
      _buildPhase == 'commit' ||
      _buildPhase == 'queued' ||
      _buildPhase == 'building';

  bool get _busy => _running || _building;

  void _showBuildLocked() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('البناء جارٍ — انتظر حتى ينتهي حتى لا تضيع حالة البناء.'))));
  }

  StageRun _stageOf(String deptId) => _p.stages.firstWhere(
        (s) => s.deptId == deptId,
        orElse: () => StageRun(deptId: deptId),
      );

  int get _doneCount =>
      _p.stages.where((s) => s.status == StageStatus.done).length;

  /// الزر الواحد: يشغّل الأقسام بالترتيب، ثم يبني الـAPK، ثم يعرض الرابط.
  Future<void> _runAll() async {
    if (_busy) return;
    final app = AppScope.of(context);
    setState(() {
      _running = true;
      _stopRequested = false;
      _calls = 0;
      _buildPhase = 'idle';
      _buildMsg = '';
      _buildLog = '';
      _apkUrl = '';
      _releaseUrl = '';
      _previousArtifact = false;
    });
    final engine = StudioEngine(_net);
    var out = _p;
    Object? failure;
    try {
      out = await engine.run(
        _p,
        app.settings,
        force: true,
        shouldStop: () => _stopRequested,
        onUpdate: (p) {
          out = p;
          if (!mounted) return;
          setState(() => _p = p);
        },
        onCall: (kind, error) {
          if (error == null) _calls++;
          app.noteCallResult(kind, error: error);
        },
      );
    } catch (e) {
      failure = e;
    } finally {
      await app.upsertProject(out);
      if (mounted) {
        setState(() {
          _p = out;
          _running = false;
        });
      }
    }
    if (!mounted) return;
    // «وقف» يوقف فعلًا: لا بناء بعد الوقف، ولا بناء على مخرج قديم
    // بعد فشل قسم أو استثناء. البناء قرار منفصل بزر «ابنِ فقط».
    if (_stopRequested) {
      setState(() {
        _buildPhase = 'idle';
        _buildMsg = tr('توقّف التشغيل بطلبك، فلم يبدأ البناء.');
      });
      return;
    }
    if (failure != null) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = tr(
            'توقّف التشغيل: ${redactSecrets('$failure', secrets: app.settings.allSecrets)}');
      });
      return;
    }
    if (out.stages.any((s) => s.status == StageStatus.failed)) {
      setState(() {
        _buildPhase = 'idle';
        _buildMsg = tr(
            'توقّف قسم، فلم يبدأ البناء على مخرج قديم. أصلح السبب ثم أعد التشغيل، أو اضغط «ابنِ فقط» إن أردت بناء الكود الحالي كما هو.');
      });
      return;
    }
    await _build(out, app);
  }

  /// «ابنِ فقط»: يبني الكود الحالي على GitHub دون إعادة تشغيل
  /// الأقسام الخمسة واستهلاك حصة المزوّدين.
  Future<void> _buildOnly() async {
    if (_busy) return;
    final app = AppScope.of(context);
    _reloadLatest();
    setState(() {
      _buildPhase = 'idle';
      _buildMsg = '';
      _buildLog = '';
      _apkUrl = '';
      _releaseUrl = '';
      _previousArtifact = false;
      _needsSetup = false;
    });
    await _build(_p, app);
  }

  void _requestStop() {
    setState(() => _stopRequested = true);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('سيتوقّف قبل القسم التالي — والطلب الجاري لا يُلغى.')),
    ));
  }

  /// البناء نفسه الذي يبنيه التطبيق من صفحة المشروع: يكتب الكود في مستودع
  /// العمل الخاص، وينتظر التشغيل، ويقرأ الإصدار، ولا يعرض رابطًا مكسورًا.
  Future<void> _build(Project p, AppState app) async {
    final gh = app.settings.github;
    final code = p.stages.where((s) => s.deptId == 'code');
    final hasCode = code.isNotEmpty &&
        code.first.status == StageStatus.done &&
        code.first.output.trim().isNotEmpty;
    if (!gh.ready) {
      setState(() {
        _buildPhase = 'off';
        _needsSetup = true;
        _buildMsg =
            tr('لا يوجد توكن أو مستودع — أدخلهما في «المفاتيح» ليُبنى الـAPK.');
      });
      return;
    }
    if (!hasCode) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg =
            tr('لا يوجد كود من قسم البرمجة — والبناء يحتاج main.dart أولًا.');
      });
      return;
    }
    // لا بناء دون اعتماد مخطط، كما في صفحة المشروع تماماً: مركز
    // التشغيل لا يتجاوز بوابة الشكل والشاشات.
    if (p.blueprint == null || !p.blueprintApproved) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = tr(
            'قبل البناء: اقترح المخطط واعتمده من بطاقة «المخطط» في صفحة المشروع — بطاقة واحدة تحدّد الشكل والشاشات.');
      });
      return;
    }
    var workRepo = gh.workRepoEffective;
    final plan = planRepoFiles(code.first.output, p.repoSlug,
        projectJson: p.encode(), project: p);
    if (!plan.ok && flagshipForProject(p)) {
      // محتوى مستحيل لا يُبنى: السبب كما هو، والإصلاح من صفحة المشروع
      // حيث حلقة الإصلاح المحدودة.
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = tr('محتوى اللعبة مرفوض قبل البناء: ${plan.error} — افتح صفحة المشروع واضغط البناء ليُصلحه قسم البرمجة تلقائيًا.');
        _buildLog = plan.error;
      });
      return;
    }
    // لا بناء ناجح وفي وسطه شاشة فارغة.
    final designOut = p.stages
        .firstWhere((s) => s.deptId == 'design',
            orElse: () => const StageRun(deptId: 'design'))
        .output;
    final stubs = checkCompleteness(plan.files,
        design: designOut,
        requireTheme: p.blueprintApproved,
        arabicUi: p.arabicUi,
        persistenceRequired: projectNeedsPersistence(p),
        blueprintScreens: p.blueprintApproved ? [for (final s in p.blueprint?.screens ?? const []) s.name] : const []);
    if (stubs.isNotEmpty) {
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = stubPlainMessage(stubs);
        _buildLog = stubRepairNote(stubs);
      });
      return;
    }
    final client = GitHubClient(_net, gh.token);
    setState(() {
      _buildPhase = 'commit';
      _buildMsg = tr('يُكتب الكود على $workRepo (خاص)…');
    });
    setState(() => _needsSetup = false);
    // إنشاء/التحقّق من مستودع العمل أولًا: أشهر فشل هنا هو 403 من التوكن،
    // ورسالته لازم تقول له شنو يعمل، لا رقم HTTP فقط.
    var repoNotice = '';
    try {
      final check =
          await client.resolveWorkRepo(workRepo, fallback: gh.derivedWorkRepo);
      workRepo = check.repo;
      repoNotice = check.notice;
      if (repoNotice.isNotEmpty) setState(() => _repoNotice = repoNotice);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _buildPhase = 'failed';
        _needsSetup = true;
        _buildMsg = e.message;
      });
      return;
    }
    if (repoNotice.isNotEmpty) {
      setState(() => _buildMsg =
          '$repoNotice\n${tr('يُكتب الكود على $workRepo (خاص)…')}');
    }
    String sha;
    try {
      if (!plan.ok) {
        setState(() {
          _buildPhase = 'failed';
          _buildMsg = plan.error;
        });
        return;
      }
      sha = await client.commitFiles(
        workRepo,
        plan.files,
        message: 'studio: ${p.title} · ${DateTime.now().toIso8601String()}',
        pruneUnder: 'games/${plan.slug}/lib/',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buildPhase = 'failed';
        _buildMsg = tr('توقّفت الكتابة على GitHub: ${redactSecrets('$e')}');
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _buildPhase = 'queued';
      _buildMsg = tr('كُتب الكوميت. في انتظار ظهور التشغيل…');
    });

    RunInfo? run;
    for (var i = 0; i < 15 && run == null; i++) {
      await Future<void>.delayed(widget.poll);
      if (!mounted) return;
      try {
        run = await client.runForCommit(workRepo,
            sha: sha, workflowPath: plan.workflowPath);
      } on ApiException catch (e) {
        if (e.message.contains('404') || e.message.contains('403')) {
          if (!mounted) return;
          setState(() {
            _buildPhase = 'norun';
            _buildMsg =
                tr('لم يُرجع GitHub أي تشغيل، وردّ بـ403/404 — غالبًا Actions معطّلة على الحساب أو المستودع. افتح Settings → Actions في GitHub وفعّلها.');
          });
          return;
        }
      } catch (_) {}
    }
    if (run == null) {
      // سير العمل مقيَّد بـpaths: كوميت بلا تغيير في مجلد المشروع لا يشغّله.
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
          for (final r in await client.runs(workRepo, branch: 'main')) r.id
        };
      } catch (_) {}
      var dispatched = false;
      try {
        await client.dispatchWorkflow(workRepo, wfName);
        dispatched = true;
      } catch (_) {}
      if (dispatched) {
        for (var i = 0; i < 15 && run == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 6));
          if (!mounted) return;
          try {
            final list = await client.runs(workRepo, branch: 'main');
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
          _buildPhase = 'norun';
          _buildMsg = tr('لم يظهر أي تشغيل ولم أقدر أشغّل $wfName يدويًّا. تأكّد من تفعيل Actions على المستودع، ومن وجود الملف ${plan.workflowPath} على الفرع main.');
        });
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _buildPhase = run!.status == 'queued' ? 'queued' : 'building';
      _buildMsg = run.status == 'queued'
          ? tr('التشغيل رقم ${run.runNumber} بالانتظار…')
          : tr('التشغيل رقم ${run.runNumber} يبني الآن…');
    });

    var cur = run;
    for (var i = 0; i < 90 && !cur.finished; i++) {
      await Future<void>.delayed(widget.poll);
      if (!mounted) return;
      try {
        cur = await client.runById(workRepo, cur.id) ?? cur;
      } catch (_) {}
      if (!mounted) return;
      if (cur.finished) break;
      setState(() {
        _buildPhase = cur.status == 'queued' ? 'queued' : 'building';
        _buildMsg = cur.status == 'queued'
            ? tr('التشغيل رقم ${cur.runNumber} بالانتظار…')
            : tr('التشغيل رقم ${cur.runNumber} يبني الآن… (${(i + 1) * widget.poll.inSeconds} ث)');
      });
    }

    if (!cur.finished) {
      // مهلة الانتظار ليست فشلًا: البناء قد يكمل على GitHub.
      if (!mounted) return;
      setState(() {
        _buildPhase = 'timeout';
        _buildMsg =
            tr('ما زال يبني بعد ١٢ دقيقة. افتح التشغيل على GitHub وانظر أين توقّف.');
      });
      return;
    }

    if (cur.succeeded) {
      final tag = plan.tagFor(cur.runNumber);
      String? url;
      var sizes = <String, int>{};
      try {
        url = await client.releaseApkUrl(workRepo, tag);
      } catch (_) {}
      try {
        sizes = await client.releaseAssetsWithSize(workRepo, tag);
      } catch (_) {}
      if (!mounted) return;
      final gate = buildGateProblem(sizes);
      setState(() {
        _buildPhase = gate == null ? 'done' : 'broken';
        _apkUrl = gate == null ? (url ?? '') : '';
        _releaseUrl = releasePageUrl(workRepo, tag);
        _buildMsg = gate ??
            (url == null
                ? tr('نجح البناء، لكني لم أجد ملف APK في الإصدار. افتح التشغيل على GitHub.')
                : tr('تم بناء ملف APK. حمّل الملف وثبّته على جهازك لتجربته.'));
      });
      return;
    }

    var log = '';
    try {
      final jobs = await client.jobs(workRepo, cur.id);
      final failed = jobs.where((j) => j.conclusion == 'failure').toList();
      final job =
          failed.isNotEmpty ? failed.first : (jobs.isNotEmpty ? jobs.first : null);
      if (job != null) log = await client.jobLog(workRepo, job.id);
    } catch (e) {
      log = tr('تعذّر قراءة السجل: ${redactSecrets('$e')}');
    }
    if (!mounted) return;
    setState(() {
      _buildPhase = 'failed';
      _buildMsg = tr(
          'التشغيل رقم ${cur.runNumber} فشل (${cur.conclusion.isEmpty ? tr('بدون نتيجة') : cur.conclusion}).');
      _buildLog = buildLogForDisplay(log,
          secrets: AppScope.of(context).settings.allSecrets);
    });
  }

  /// من الشاشة نفسها إلى المفاتيح — بدل ما يرجع ويبحث عن التبويب.
  Future<void> _openKeys() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(tr('المفاتيح'))),
        body: SafeArea(child: SettingsPage()),
      ),
    ));
    _reloadLatest();
  }

  Future<void> _open(String url) async {
    if (url.isEmpty) return;
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('تعذّر فتح الرابط: $url'))));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('تعذّر فتح الرابط: ${redactSecrets('$e')}'))));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// ينزّل الـAPK على الهاتف ويحفظه بمنتقي النظام، ثم يقول أين صار.
  Future<void> _saveApkToPhone() async {
    if (_apkUrl.isEmpty || _savingApk) return;
    setState(() => _savingApk = true);
    try {
      final gh = AppScope.of(context).settings.github;
      // متدفق من الشبكة إلى منتقي الحفظ: الملف لا يُحمَّل كاملًا
      // في الذاكرة، وفشل التنزيل يظهر من التدفق نفسه.
      String? path;
      try {
        path = await apkSaver(
            apkFileName(_apkUrl), apkDownloader(_apkUrl, gh.token));
      } catch (_) {
        if (!mounted) return;
        setState(() => _savingApk = false);
        _toast(tr('تعذّر تنزيل ملف الـAPK. تحقّق من الاتصال ثم أعد المحاولة.'));
        return;
      }
      if (!mounted) return;
      if (!mounted) return;
      setState(() => _savingApk = false);
      _toast(path == null || path.isEmpty
          ? tr('أُلغي الحفظ.')
          : tr('حُفظ الملف على هاتفك: $path — افتحه لتثبيت التطبيق.'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingApk = false);
      _toast(tr('تعذّر حفظ ملف الـAPK: ${redactSecrets('$e')}'));
    }
  }

  Future<void> _copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(done)));
  }

  /// البناء شيء والجودة شيء آخر: هذا السطر يقول أي واحد صار فعلًا.
  String _qualityNote() {
    if (_buildPhase != 'done') return '';
    if (_previousArtifact) {
      return tr('هذا ملف بناء سابق — جودة هذا الملف غير مؤكدة، والكود الحالي قد يكون تغيّر بعده.');
    }
    return qualityStateLine(_p);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return PopScope(
      // الرجوع أثناء تشغيل الأقسام كان يكمل بالخلفية ويتخطى البناء
      // بصمت: القفل يشمل التشغيل والبناء معًا.
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_running) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(tr(
                    'التشغيل جارٍ — اضغط «وقف» أولًا إن أردت المغادرة بعد القسم الحالي.'))));
          } else {
            _showBuildLocked();
          }
        }
      },
      child: Scaffold(
      appBar: AppBar(
        leading: _busy
            ? IconButton(
                icon: const Icon(Icons.lock_outline_rounded),
                tooltip: tr('البناء جارٍ الآن'),
                onPressed: _showBuildLocked,
              )
            : null,
        title: Text(tr('مركز التشغيل')),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: Text('$_doneCount/5',
                  style: const TextStyle(fontSize: 12.5, color: kDim)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: PrivacyLine(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          _IdeaCard(project: _p),
          const SizedBox(height: 18),
          Text(tr('الأقسام الخمسة'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final d in departments) ...[
            _DeptRow(
              dept: d,
              stage: _stageOf(d.id),
              config: app.settings.providerFor(d.id),
              demoReason: app.settings.demoReasonFor(d.id),
              onTap: _building ? _showBuildLocked : () => _openDepartment(d.id),
            ),
            const SizedBox(height: 8),
          ],
          if (_p.type != ProjectType.game) ...[
            const SizedBox(height: 2),
            Text(
              tr('هذا النوع يشغّل التصميم والبرمجة والجودة فقط؛ الفن والصوت عند الطلب.'),
              style: const TextStyle(fontSize: 11, color: kDim, height: 1.6),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _runAll,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_arrow_rounded, size: 26),
            label: Text(
              _busy ? tr('قيد التشغيل…') : tr('شغّل الكل'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
          ),
          if (_running) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _stopRequested ? null : _requestStop,
              icon: const Icon(Icons.stop_circle_outlined, size: 18),
              label: Text(
                _stopRequested
                    ? tr('سيتوقّف بعد القسم الحالي…')
                    : tr('وقف'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
          if (!_busy &&
              _stageOf('code').status == StageStatus.done &&
              _stageOf('code').output.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _buildOnly,
              icon: const Icon(Icons.rocket_launch_rounded, size: 18),
              label: Text(tr('ابنِ فقط'), style: const TextStyle(fontSize: 13)),
            ),
            const SizedBox(height: 4),
            Text(
              tr('يبني الكود الحالي على GitHub دون إعادة تشغيل الأقسام — بلا طلبات مزوّد.'),
              style: const TextStyle(fontSize: 11, color: kDim, height: 1.6),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _calls > 0
                ? tr('استُهلك في هذا التشغيل: $_calls طلب')
                : tr('الترتيب ثابت: التصميم ← البرمجة ← الفن ← الصوت ← الجودة، ثم يُبنى الـAPK.'),
            style: const TextStyle(fontSize: 11, color: kDim, height: 1.6),
          ),
          const SizedBox(height: 18),
          _ResultCard(
            doneCount: _doneCount,
            totalCount: departments.length,
            onOpenKeys: _needsSetup && !_building ? _openKeys : null,
            phase: _buildPhase,
            message: _buildMsg,
            log: _buildLog,
            notice: _repoNotice,
            apkUrl: _apkUrl,
            releaseUrl: _releaseUrl,
            onDownload: _saveApkToPhone,
            onOpenInBrowser: () => _open(_apkUrl),
            savingApk: _savingApk,
            onRelease: () => _open(_releaseUrl),
            onCopyApk: () => _copy(_apkUrl, tr('نُسخ الرابط')),
            onCopyLog: () => _copy(_buildLog, tr('نُسخ السجل')),
            failedStages: [
              for (final s in _p.stages)
                if (s.status == StageStatus.failed) s
            ],
            demoNotes: [
              for (final s in _p.stages)
                if (s.demo && s.status == StageStatus.done)
                  '${tr(departmentFor(_p.type, s.deptId)?.name ?? s.deptId)}: '
                      '${demoReasonText(app.settings.demoReasonFor(s.deptId))}'
            ],
            qualityNote: _qualityNote(),
            secrets: AppScope.of(context).settings.allSecrets,
          ),
        ],
      ),
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  final Project project;
  const _IdeaCard({required this.project});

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
              Expanded(
                child: Text(tr('الفكرة الحالية'),
                    style: TextStyle(
                        fontSize: 12, color: kDim, fontWeight: FontWeight.w600)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: kAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(project.type.labelAr,
                    style: const TextStyle(fontSize: 10, color: kAccent)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(project.title.isEmpty ? '—' : project.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(project.idea.isEmpty ? '—' : project.idea,
              style: const TextStyle(fontSize: 13, height: 1.7)),
        ],
      ),
    );
  }
}

class _DeptRow extends StatelessWidget {
  final Department dept;
  final StageRun stage;
  final ProviderConfig config;
  final String demoReason;
  final VoidCallback? onTap;

  const _DeptRow({
    required this.dept,
    required this.stage,
    required this.config,
    this.demoReason = '',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (stage.status) {
      StageStatus.pending => (const Color(0xFF5B6673), tr('جاهز')),
      StageStatus.running => (kAccent, tr('قيد التشغيل')),
      StageStatus.done => (kGreen, tr('انتهى')),
      StageStatus.failed => (kRed, tr('فشل')),
    };
    final model = config.modelOrDefault;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: stage.status == StageStatus.failed
                ? kRed.withValues(alpha: 0.5)
                : kLine),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1B232C),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(tr(dept.number),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(dept.name),
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  // لا نسمّي مزوّدًا بلا مفتاح: القسم يعمل عندها بنسخة تجريبية.
                  !config.usable
                      ? tr('نسخة تجريبية — ${demoReasonText(demoReason)}')
                      : (model.isEmpty
                          ? providerShort(config.kind)
                          : '${providerShort(config.kind)} · $model'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: kDim),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (stage.status == StageStatus.running) ...[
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
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 18, color: kDim),
        ],
      ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final int doneCount;
  final int totalCount;
  final VoidCallback? onOpenKeys;
  final String phase;
  final String message;
  final String log;

  /// تنبيه مستودع العمل: يُعرض دائمًا حتى لا يضيع بين رسائل البناء.
  final String notice;
  final String apkUrl;
  final String releaseUrl;
  final VoidCallback onDownload;
  final VoidCallback onOpenInBrowser;
  final bool savingApk;
  final VoidCallback onRelease;
  final VoidCallback onCopyApk;
  final VoidCallback onCopyLog;

  /// الأقسام التي فشلت ولماذا — الرسالة اللي وصلت، لا تخمين.
  final List<StageRun> failedStages;
  final List<String> demoNotes;

  /// حالة الجودة بعد البناء: راجع أو لا.
  final String qualityNote;

  /// مفاتيح المزوّدين — تُخفى قبل عرض أي نص أصلي منهم.
  final List<String> secrets;

  const _ResultCard({
    this.demoNotes = const [],
    required this.doneCount,
    required this.totalCount,
    this.onOpenKeys,
    required this.phase,
    required this.message,
    required this.log,
    this.notice = '',
    required this.apkUrl,
    required this.releaseUrl,
    required this.onDownload,
    required this.onOpenInBrowser,
    this.savingApk = false,
    required this.onRelease,
    required this.onCopyApk,
    required this.onCopyLog,
    this.failedStages = const [],
    this.qualityNote = '',
    this.secrets = const [],
  });

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (phase) {
      'commit' => (kAccent, tr('يكتب الكود')),
      'queued' => (kAccent, tr('بالانتظار')),
      'building' => (kAccent, tr('يبني')),
      'done' => (kGreen, tr('تم بناء ملف APK')),
      'timeout' => (kAmber, tr('ما زال يبني')),
      'broken' || 'failed' || 'norun' => (kRed, tr('فشل')),
      'off' => (kAmber, tr('بانتظار الإعداد')),
      _ => (const Color(0xFF5B6673), tr('ما بدأ')),
    };
    final failed = phase == 'failed' || phase == 'norun' || phase == 'broken';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: failed ? kRed.withValues(alpha: 0.5) : kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('النتيجة'),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontSize: 11,
                        color: color,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tr('الأقسام: $doneCount من $totalCount انتهت.'),
            style: const TextStyle(fontSize: 11, color: kDim),
          ),
          if (failed && doneCount == totalCount) ...[
            const SizedBox(height: 6),
            Text(
              tr('الأقسام الخمسة انتهت — الذي فشل هو بناء الـAPK، لا تشغيل الأقسام.'),
              style: const TextStyle(fontSize: 11.5, color: kAmber, height: 1.6),
            ),
          ],
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(message,
                style: TextStyle(
                    fontSize: 12, color: failed ? kRed : kText, height: 1.6)),
          ],
          if (notice.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(notice,
                style: const TextStyle(
                    fontSize: 11.5, color: kAmber, height: 1.6)),
          ],
          if (qualityNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(qualityNote,
                style: const TextStyle(fontSize: 11.5, color: kDim, height: 1.6)),
          ],
          if (demoNotes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: kAmber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kAmber.withValues(alpha: 0.35)),
              ),
              child: Text(
                tr('نسخة تجريبية: ${demoNotes.length} من $totalCount أقسام — ${demoNotes.join(' · ')}.'),
                style: const TextStyle(fontSize: 11, color: kAmber, height: 1.5),
              ),
            ),
          ],
          if (failedStages.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('سبب التوقف'),
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: kRed)),
            for (final s in failedStages) ...[
              const SizedBox(height: 6),
              Builder(builder: (context) {
                final dept = departmentById(s.deptId)?.name ?? s.deptId;
                final why =
                    s.error.trim().isEmpty ? tr('بلا رسالة') : s.error.trim();
                return Text(
                  tr('قسم $dept: $why'),
                  style:
                      const TextStyle(fontSize: 11.5, color: kText, height: 1.6),
                );
              }),
              if (s.errorRaw.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(
                  redactSecrets(s.errorRaw.trim(), secrets: secrets),
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF8B98A5), height: 1.5),
                ),
              ],
            ],
          ],
          if (onOpenKeys != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onOpenKeys,
              icon: const Icon(Icons.vpn_key_rounded, size: 18),
              label: Text(tr('افتح المفاتيح')),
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
                  Text(tr('رابط الـAPK'),
                      style: TextStyle(fontSize: 11, color: kDim)),
                  const SizedBox(height: 4),
                  SelectableText(apkUrl,
                      style: const TextStyle(fontSize: 11.5, color: kAccent)),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: onCopyApk,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(tr('انسخ الرابط')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onDownload,
              icon: savingApk
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.download_rounded),
              label: Text(tr('نزّل الـAPK على الهاتف')),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onOpenInBrowser,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(tr('افتح الرابط في المتصفح')),
              ),
            ),
            if (releaseUrl.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onRelease,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(tr('صفحة الإصدار')),
                ),
              ),
          ] else if (phase == 'idle') ...[
            const SizedBox(height: 8),
            Text(tr('لم يُبنَ بعد — شغّل الكل ليظهر رابط الـAPK.'),
                style: const TextStyle(fontSize: 11.5, color: kDim, height: 1.6)),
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
            TextButton.icon(
              onPressed: onCopyLog,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(tr('انسخ السجل')),
            ),
          ],
        ],
      ),
    );
  }
}
