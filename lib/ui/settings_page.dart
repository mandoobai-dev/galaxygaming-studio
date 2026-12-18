import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine.dart';
import '../github.dart';
import '../model.dart';
import '../net.dart';
import '../github.dart';
import '../library.dart';
import '../lock.dart';
import '../security.dart';
import 'lock_page.dart';
import '../net.dart';
import '../main.dart';
import '../store.dart';
import '../theme.dart';
import '../l10n.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loaded = false;
  final Map<ProviderKind, TextEditingController> _key = {};
  final Map<ProviderKind, TextEditingController> _model = {};
  final Map<ProviderKind, TextEditingController> _base = {};
  final Map<ProviderKind, TextEditingController> _cap = {};
  final Set<ProviderKind> _checking = {};
  final Set<ProviderKind> _reveal = {};
  Map<String, ProviderKind> _assign = {};

  final TextEditingController _ghToken = TextEditingController();
  final TextEditingController _ghRepo = TextEditingController();
  final TextEditingController _ghWork = TextEditingController();
  final TextEditingController _cfToken = TextEditingController();
  final TextEditingController _cfAccount = TextEditingController();
  final TextEditingController _zaiKey = TextEditingController();
  bool _ghPrivate = false;
  bool _ghChecking = false;
  String _ghStatus = '';
  bool _ghReveal = false;
  bool _voice = true;
  bool _muted = false;
  final LockStore _lock = LockStore();
  bool _lockOn = false;
  bool _lockBio = false;
  String _lang = 'ar';
  List<CustomProvider> _customs = [];
  Map<String, String> _customAssign = {};
  Map<String, String> _deptModel = {};
  int _tab = 0;
  String _snapshot = '';
  bool _dirty = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final s = AppScope.of(context).settings;
    for (final k in ProviderKind.values) {
      final c = s.providers[k] ?? ProviderConfig(kind: k);
      _key[k] = TextEditingController(text: c.apiKey);
      _model[k] = TextEditingController(text: c.model);
      _base[k] = TextEditingController(text: c.baseUrl);
      _cap[k] = TextEditingController(
          text: c.dailyCap > 0 ? c.dailyCap.toString() : '');
    }
    _assign = Map<String, ProviderKind>.from(s.assignment);
    _ghToken.text = s.github.token;
    // لا مستودع مطوّر مكتوب افتراضيًا: خانة كل مستخدم تبدأ فارغة
    // أو بما حفظه هو.
    _ghRepo.text = s.github.repo;
    _ghWork.text = s.github.workRepo;
    _cfToken.text = s.cfToken;
    _cfAccount.text = s.cfAccount;
    _zaiKey.text = s.zaiKey;
    _ghPrivate = s.github.privateRepo;
    _voice = s.voiceEnabled;
    _muted = s.muted;
    _lang = s.language;
    _customs = List<CustomProvider>.from(s.customs);
    _customAssign = Map<String, String>.from(s.customAssignment);
    _deptModel = Map<String, String>.from(s.deptModel);
    _snapshot = _fingerprint();
    for (final c in [..._key.values, ..._model.values, ..._base.values,
        ..._cap.values, _ghToken, _ghRepo, _ghWork, _cfToken, _cfAccount, _zaiKey]) {
      c.addListener(_markDirty);
    }
    _loadLock();
  }

  Future<void> _loadLock() async {
    final on = await _lock.isEnabled();
    final bio = await _lock.biometricEnabled();
    if (!mounted) return;
    setState(() {
      _lockOn = on;
      _lockBio = bio;
    });
  }

  Future<void> _setPin() async {
    final pin = await _askPin(tr('اختر رمزًا من أربعة أرقام'), confirm: true);
    if (pin == null) return;
    await _lock.setPin(pin, biometric: _lockBio);
    await _loadLock();
  }

  Future<void> _askPinThenSet() async {
    final current = await _askPin(tr('أدخل الرمز الحالي'));
    if (current == null) return;
    if (!await _lock.verifyPin(current)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('الرمز الحالي غير صحيح.'))));
      return;
    }
    await _setPin();
  }

  Future<void> _askPinThenDisable() async {
    final current = await _askPin(tr('أدخل الرمز الحالي لإطفاء القفل'));
    if (current == null) return;
    if (!await _lock.verifyPin(current)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('الرمز الحالي غير صحيح.'))));
      return;
    }
    await _lock.disable();
    await _loadLock();
  }

  /// نافذة رمز: أربعة أرقام، وتأكيد عند اختيار رمز جديد. تعيد null عند الإلغاء.
  Future<String?> _askPin(String title, {bool confirm = false}) async {
    final first = TextEditingController();
    final second = TextEditingController();
    var error = '';
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kCard,
          title: Text(title, style: const TextStyle(fontSize: 15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: first,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                    labelText: tr('الرمز'), counterText: '', isDense: true),
              ),
              if (confirm) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: second,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                      labelText: tr('أعد الرمز'), counterText: '', isDense: true),
                ),
              ],
              if (error.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(error,
                    style: const TextStyle(fontSize: 11.5, color: kRed)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(tr('إلغاء'))),
            FilledButton(
              onPressed: () {
                final a = first.text.trim();
                if (!isValidPin(a)) {
                  setLocal(() => error = tr('الرمز أربعة أرقام.'));
                  return;
                }
                if (confirm && a != second.text.trim()) {
                  setLocal(() => error = tr('الرمزان غير متطابقين.'));
                  return;
                }
                Navigator.of(ctx).pop(a);
              },
              child: Text(tr('حفظ')),
            ),
          ],
        ),
      ),
    );
    first.dispose();
    second.dispose();
    return result;
  }

  @override
  void dispose() {
    for (final c in [
      ..._key.values,
      ..._model.values,
      ..._base.values,
      ..._cap.values,
      _ghToken,
      _ghRepo,
      _ghWork,
      _cfToken,
      _cfAccount,
      _zaiKey,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _fingerprint() => [
        for (final k in ProviderKind.values)
          '${_key[k]?.text}|${_model[k]?.text}|${_base[k]?.text}|${_cap[k]?.text}',
        _ghToken.text, _ghRepo.text, _ghWork.text, '$_ghPrivate',
        _cfToken.text, _cfAccount.text, _zaiKey.text,
        '$_voice', '$_muted', _assign.toString(), _customAssign.toString(),
        _deptModel.toString(),
        [for (final c in _customs) '${c.id}${c.name}${c.baseUrl}${c.model}'].join(','),
      ].join('~');

  void _markDirty() {
    final d = _fingerprint() != _snapshot;
    if (d != _dirty && mounted) setState(() => _dirty = d);
  }

  void _discard() {
    // إعادة تحميل من الإعدادات المحفوظة: أبسط تراجع آمن بلا فقدان.
    final s = AppScope.of(context).settings;
    setState(() {
      for (final k in ProviderKind.values) {
        final c = s.providers[k] ?? ProviderConfig(kind: k);
        _key[k]?.text = c.apiKey; _model[k]?.text = c.model;
        _base[k]?.text = c.baseUrl;
        _cap[k]?.text = c.dailyCap > 0 ? c.dailyCap.toString() : '';
      }
      _assign = Map<String, ProviderKind>.from(s.assignment);
      _ghToken.text = s.github.token;
      _ghRepo.text = s.github.repo;
      _ghWork.text = s.github.workRepo;
      _cfToken.text = s.cfToken; _cfAccount.text = s.cfAccount; _zaiKey.text = s.zaiKey;
      _ghPrivate = s.github.privateRepo;
      _voice = s.voiceEnabled; _muted = s.muted;
      _customs = List<CustomProvider>.from(s.customs);
      _customAssign = Map<String, String>.from(s.customAssignment);
      _deptModel = Map<String, String>.from(s.deptModel);
      _dirty = false;
    });
    _snapshot = _fingerprint();
  }

  ProviderConfig _config(ProviderKind k) {
    final cap = int.tryParse(_cap[k]!.text.trim()) ?? 0;
    return ProviderConfig(
      kind: k,
      apiKey: _key[k]!.text.trim(),
      model: _model[k]!.text.trim(),
      baseUrl: _base[k]!.text.trim(),
      dailyCap: cap < 0 ? 0 : cap,
    );
  }

  GitHubConfig _github() => GitHubConfig(
        token: _ghToken.text.trim(),
        repo: _ghRepo.text.trim(),
        workRepo: _ghWork.text.trim(),
        privateRepo: _ghPrivate,
      );

  Future<void> _check(ProviderKind k) async {
    final cfg = _config(k);
    setState(() => _checking.add(k));
    try {
      final all = await fetchModels(IoTransport(), cfg);
      // لا نعرض موديلًا لا يستطيع مفتاح مجاني نداءه — ولا نقترحه عليه.
      final models =
          all.where((m) => !isEnterpriseOnlyModel(m)).toList(growable: false);
      if (!mounted) return;
      setState(() => _checking.remove(k));
      final hidden = all.length - models.length;
      final picked = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: kCard,
          title: Text(tr('المفتاح يعمل · ${models.length} موديل')),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hidden > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                        tr('أُخفيت $hidden موديلات لا يعمل بها مفتاح مجاني (Enterprise).'),
                        style: const TextStyle(fontSize: 11, color: kAmber)),
                  ),
                if (isEnterpriseOnlyModel(cfg.modelOrDefault))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                        tr('الموديل المكتوب حاليًّا (${cfg.modelOrDefault}) لا يعمل بمفتاح مجاني — اختر من القائمة.'),
                        style: const TextStyle(fontSize: 11, color: kRed)),
                  ),
                Expanded(
                  child: ListView.builder(
              itemCount: models.length,
              itemBuilder: (c, i) => ListTile(
                dense: true,
                title: Text(models[i], style: const TextStyle(fontSize: 13)),
                trailing: models[i] == cfg.modelOrDefault
                    ? const Icon(Icons.check_rounded, size: 18, color: kGreen)
                    : null,
                onTap: () => Navigator.pop(ctx, models[i]),
              ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(tr('اقفل'))),
          ],
        ),
      );
      if (picked != null) setState(() => _model[k]!.text = picked);
    } catch (e) {
      if (!mounted) return;
      setState(() => _checking.remove(k));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('فشل: ${redactSecrets('$e', secrets: [cfg.apiKey])}')),
        duration: const Duration(seconds: 7),
      ));
    }
  }

  Future<void> _checkGithub() async {
    final gh = _github();
    if (!gh.ready) {
      setState(() => _ghStatus = tr('أدخل التوكن واسم المستودع أولًا (owner/repo).'));
      return;
    }
    setState(() {
      _ghChecking = true;
      _ghStatus = tr('جارٍ الاختبار…');
    });
    final client = GitHubClient(IoTransport(), gh.token);
    try {
      final user = await client.me();
      final exists = await client.repoExists('${gh.owner}/${gh.name}');
      if (!mounted) return;
      setState(() {
        _ghChecking = false;
        _ghStatus = exists
            ? tr('التوكن يعمل لحساب ${user.login} · المستودع ${gh.owner}/${gh.name} موجود.')
            : tr('التوكن يعمل لحساب ${user.login} · المستودع ${gh.owner}/${gh.name} غير موجود. ' 'أنشئه مرة واحدة من المتصفح (فارغًا، ومع README)، ثم ارجع إلى هنا.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ghChecking = false;
        _ghStatus = tr('فشل: ${redactSecrets('$e', secrets: [gh.token])}');
      });
    }
  }

  /// تصدير مشروع كنص: بينتسخ، وينحفظ بملف يشاركه من تلفونه.
  Future<void> _exportProject(Project p) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: p.encode()));
    messenger.showSnackBar(SnackBar(
      content: Text(tr('نُسخ مشروع «${p.title}» — ${p.encode().length} حرفًا. الصقه في أي مكان تريد.')),
    ));
  }

  /// استيراد: يلصق النص، ويتحقق منه قبل ما ينحفظ.
  Future<void> _importProject() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text(tr('استيراد مشروع')),
        content: TextField(
          controller: ctrl,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(
            hintText: tr('الصق نص المشروع المصدَّر هنا'),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('إلغاء'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('استورد'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final p = Project.decode(ctrl.text.trim());
      // l10n:content
      if (p.title.isEmpty) throw const FormatException('بدون اسم');
      await app.upsertProject(p);
      messenger.showSnackBar(
          SnackBar(content: Text(tr('استُورد مشروع «${p.title}».'))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr('هذا النص ليس مشروعًا صالحًا. تأكّد من نسخ النص كاملًا.'))));
    }
  }

  /// استرجاع من GitHub: بيقرأ projects/*.json من المستودع ويضيفها.
  Future<void> _restoreFromGitHub() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final gh = app.settings.github;
    if (!gh.ready) {
      messenger.showSnackBar(SnackBar(
          content: Text(tr('يلزم توكن ومستودع في بطاقة GitHub أولًا.'))));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(tr('جارٍ القراءة من GitHub…'))));
    final client = GitHubClient(IoTransport(), gh.token);
    try {
      final paths = await client.listProjectFiles(gh.workRepoEffective);
      if (paths.isEmpty) {
        messenger.showSnackBar(SnackBar(
            content: Text(tr('لم أجد مشاريع محفوظة في هذا المستودع.'))));
        return;
      }
      var added = 0;
      for (final path in paths) {
        final text = await client.fileText(gh.workRepoEffective, path);
        if (text == null || text.trim().isEmpty) continue;
        try {
          final p = Project.decode(text);
          if (p.title.isEmpty) continue;
          await app.upsertProject(p);
          added++;
        } catch (_) {
          continue;
        }
      }
      messenger.showSnackBar(SnackBar(
          content: Text(added == 0
              ? tr('الملفات موجودة، لكن تعذّر عليّ قراءتها كمشاريع.')
              : tr('استُعيد $added مشروع.'))));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(tr('تعذّر القراءة من GitHub: ${redactSecrets('$e', secrets: app.settings.allSecrets)}'))));
    }
  }

  Future<void> _confirmDeleteAll() async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        title: Text(tr('هل تريد مسح كل البيانات؟')),
        content: Text(
          tr('يُمحى كل شيء من هذا الهاتف:\n• كل المشاريع ومخرجاتها ونسخها وملفاتها المرفوعة\n• مفاتيح المزوّدين وإعداداتها وتوكن GitHub\n• قفل التطبيق ورمزه والبلاغات\n• سجل الاستخدام اليومي\n\nلا توجد نسخة احتياطية عندنا، ولا يُستعاد شيء بعد المسح.'),
          style: TextStyle(fontSize: 12.5, height: 1.7),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('امسح')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await app.deleteAll();
    if (!mounted) return;
    // الصفحة الحيّة تحمل المفاتيح في حقولها: نعيد تحميلها من الحالة
    // الممسوحة فورًا، فلا يُحيي حفظٌ لاحق ما مُسح.
    _discard();
    setState(() {
      _ghStatus = '';
      _reveal.clear();
      _ghReveal = false;
    });
    await _loadLock();
    messenger.showSnackBar(SnackBar(content: Text(tr('تم مسح كل شيء.'))));
  }

  /// إضافة موديل: اسم، عنوان، مفتاح، معرّف الموديل.
  /// التحقق داخل الحوار نفسه: خطأ التحقق يُظهر السبب ويُبقي الحوار
  /// مفتوحًا بمدخلاته، لا يُغلقه ويمسح ما كتبه المستخدم.
  Future<void> _addCustom() async {
    final name = TextEditingController();
    final base = TextEditingController(text: 'https://');
    final key = TextEditingController();
    final model = TextEditingController();
    var vision = false;
    var assignToCode = false;
    var hint = '';
    var error = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: kCard,
          title: Text(tr('أضف موديلًا')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in endpointPresets)
                      ActionChip(
                        label:
                            Text(p.name, style: const TextStyle(fontSize: 12)),
                        onPressed: () => setLocal(() {
                          name.text = p.name;
                          base.text = p.baseUrl;
                          model.text = p.model;
                          if (p.vision) vision = true;
                          hint = p.hint;
                          error = '';
                        }),
                      ),
                  ],
                ),
                if (hint.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: kAmber.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: kAmber.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      tr(hint),
                      style: const TextStyle(
                          fontSize: 11, color: kAmber, height: 1.5),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                      labelText: tr('الاسم الظاهر'),
                      floatingLabelBehavior: FloatingLabelBehavior.always),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: base,
                  decoration: InputDecoration(
                      labelText: tr('العنوان (Base URL)'),
                      hintText: 'https://api.example.com/v1',
                      floatingLabelBehavior: FloatingLabelBehavior.always),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: key,
                  obscureText: true,
                  decoration: InputDecoration(
                      labelText: tr('المفتاح'), isDense: true),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: model,
                  decoration: InputDecoration(
                      labelText: tr('معرّف الموديل'),
                      hintText: tr('مثال: gpt-4o-mini'),
                      floatingLabelBehavior: FloatingLabelBehavior.always),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: vision,
                  onChanged: (v) => setLocal(() => vision = v),
                  title: Text(tr('يقرأ الصور'),
                      style: const TextStyle(fontSize: 12.5)),
                  subtitle: Text(
                    tr('فعّله إذا كانت الخدمة تقبل صورًا مع الطلب — مراجعة الجودة تحتاجه لكي تقرأ لقطات البناء.'),
                    style: const TextStyle(fontSize: 10.5, color: kDim),
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: assignToCode,
                  onChanged: (v) => setLocal(() => assignToCode = v),
                  title: Text(tr('وجّهه لقسم البرمجة'),
                      style: const TextStyle(fontSize: 12.5)),
                  subtitle: Text(
                    tr('يصبح هذا الموديل مزوّد قسم البرمجة بدل الافتراضي.'),
                    style: const TextStyle(fontSize: 10.5, color: kDim),
                  ),
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(error,
                      style: const TextStyle(fontSize: 12, color: kRed, height: 1.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('إلغاء'))),
            FilledButton(
                onPressed: () {
                  if (name.text.trim().isEmpty || model.text.trim().isEmpty) {
                    setLocal(() => error = tr('الاسم ومعرّف الموديل مطلوبان.'));
                    return;
                  }
                  final problem = baseUrlProblem(base.text);
                  if (problem != null) {
                    setLocal(() => error = problem);
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text(tr('أضف'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _customs = [
        ..._customs,
        CustomProvider(
          id: id,
          name: name.text.trim(),
          baseUrl: base.text.trim(),
          apiKey: key.text.trim(),
          model: model.text.trim(),
          vision: vision,
        ),
      ];
      if (assignToCode) _customAssign['code'] = id;
    });
  }

  /// تغيير اللغة يطبّق ويُحفظ فورًا — لا ينتظر زر «احفظ».
  /// يحفظ الإعدادات المحفوظة نفسها مع اللغة الجديدة، فلا يُثبّت تعديلات
  /// أخرى ما زالت غير محفوظة على هذه الصفحة.
  Future<void> _pickLanguage(String lang) async {
    if (lang == _lang) return;
    setState(() => _lang = lang);
    final app = AppScope.of(context);
    await app.saveSettings(app.settings.copyWith(language: lang));
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    for (final c in _customs) {
      final problem = baseUrlProblem(c.baseUrl);
      if (problem != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('«${c.name}»: $problem')));
        return;
      }
    }
    for (final k in ProviderKind.values) {
      final custom = _base[k]!.text.trim();
      if (custom.isEmpty) continue;
      final problem = baseUrlProblem(custom);
      if (problem != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('عنوان ${providerShort(k)}: $problem'))));
        return;
      }
    }
    final providers = <ProviderKind, ProviderConfig>{
      for (final k in ProviderKind.values) k: _config(k),
    };
    await app.saveSettings(StudioSettings(
      providers: providers,
      assignment: _assign,
      github: _github(),
      voiceEnabled: _voice,
      muted: _muted,
      language: _lang,
      customs: _customs,
      customAssignment: _customAssign,
      cfToken: _cfToken.text.trim(),
      cfAccount: _cfAccount.text.trim(),
      zaiKey: _zaiKey.text.trim(),
      deptModel: _deptModel,
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('تم الحفظ'))));
    _snapshot = _fingerprint();
    if (mounted) setState(() => _dirty = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dirty = _snapshot.isNotEmpty && _fingerprint() != _snapshot;
    return Stack(children: [
    ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 96),
      children: [
        Text(tr('المفاتيح'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(tr('يُدخل مفتاح كل مزوّد هنا، وتبقى المفاتيح على هاتفك داخل مساحة التطبيق، ولا تخرج إلى أي جهة إلا إلى مزوّد الخدمة وقت الطلب.'),
          style: TextStyle(fontSize: 12.5, color: kDim, height: 1.7),
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: [
            ButtonSegment(value: 0, label: Text(tr('المزوّدون'))),
            const ButtonSegment(value: 1, label: Text('GitHub')),
            ButtonSegment(value: 2, label: Text(tr('التطبيق'))),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        const SizedBox(height: 18),
        if (_tab == 0) ...[
        for (final k in ProviderKind.values) ...[
          _ProviderCard(
            kind: k,
            keyCtrl: _key[k]!,
            modelCtrl: _model[k]!,
            baseCtrl: _base[k]!,
            capCtrl: _cap[k]!,
            reveal: _reveal.contains(k),
            checking: _checking.contains(k),
            usage: app.usageFor(k),
            remaining: app.remainingToday(k),
            quotaNote: '',
            onReveal: () => setState(() {
              if (_reveal.contains(k)) {
                _reveal.remove(k);
              } else {
                _reveal.add(k);
              }
            }),
            onCheck: () => _check(k),
          ),
          const SizedBox(height: 12),
        ],
        ],
        if (_tab == 1) ...[
        _GitHubCard(
          tokenCtrl: _ghToken,
          repoCtrl: _ghRepo,
          workCtrl: _ghWork,
          privateRepo: _ghPrivate,
          reveal: _ghReveal,
          checking: _ghChecking,
          status: _ghStatus,
          onReveal: () => setState(() => _ghReveal = !_ghReveal),
          onPrivate: (v) => setState(() => _ghPrivate = v),
          onCheck: _checkGithub,
        ),
        ],
        if (_tab == 0) ...[
        const SizedBox(height: 18),
        _SectionHead(tr('موديلاتك')),
        _Card(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Text(tr('أي خدمة تتحدث صيغة OpenAI: اسم تختاره أنت، وعنوان، ومفتاح، ومعرّف الموديل. ' 'من هنا يصبح القسم الخامس حقيقيًا، ويدخل أي مزوّد جديد دون تحديث التطبيق.'),
              style: TextStyle(fontSize: 11, color: kDim, height: 1.6),
            ),
          ),
          if (_customs.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(tr('لم تُضف أي موديل بعد.'),
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF5B6673))),
            ),
          for (final c in _customs)
            ListTile(
              dense: true,
              title: Text(c.name, style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                tr('${c.model} · ${c.baseUrl}${c.ready ? '' : tr(' · ناقص مفتاح أو عنوان')}${c.vision ? tr(' · يقرأ الصور') : ''}'),
                style: const TextStyle(fontSize: 10.5, color: kDim),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded, size: 16, color: kDim),
                onPressed: () => setState(() {
                  _customs = [for (final x in _customs) if (x.id != c.id) x];
                  _customAssign = {
                    for (final e in _customAssign.entries)
                      if (e.value != c.id) e.key: e.value,
                  };
                }),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _addCustom,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(tr('أضف موديلًا'),
                    style: TextStyle(fontSize: 12.5)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        Text(tr('أي مزوّد يخدم أي قسم'),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('الافتراضي: التصميم ChatGPT، والبرمجة Claude، والفن Gemini، والصوت DeepSeek، والجودة والإنتاج رابط مخصص. غيّرها متى شئت.'),
          style: TextStyle(fontSize: 12, color: kDim, height: 1.7),
        ),
        const SizedBox(height: 12),
        for (final d in departments) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kLine),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(d.name),
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                      if (app.settings
                          .providerFor(d.id)
                          .baseOrDefault
                          .toLowerCase()
                          .contains('api.groq.com'))
                        InkWell(
                          onTap: () async {
                            final picked = await showMenu<String>(
                              context: context,
                              items: [
                                for (final m in groqFreeModels)
                                  PopupMenuItem(
                                      value: m,
                                      child: Text(m,
                                          style: const TextStyle(
                                              fontSize: 12.5))),
                                PopupMenuItem(
                                    value: 'default',
                                    child: Text(tr('الافتراضي'),
                                        style:
                                            const TextStyle(fontSize: 12))),
                              ],
                            );
                            if (picked == null || !mounted) return;
                            setState(() {
                              if (picked == 'default') {
                                _deptModel.remove(d.id);
                              } else {
                                _deptModel[d.id] = picked;
                              }
                            });
                          },
                          child: Text(
                            tr('الموديل: ${_deptModel[d.id] ?? defaultGroqModelFor(d.id)}'),
                            style: const TextStyle(
                                fontSize: 10.5, color: kAccent),
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  color: kCard,
                  onSelected: (v) => setState(() {
                    if (v.startsWith('custom:')) {
                      _customAssign[d.id] = v.substring(7);
                    } else if (v == 'default') {
                      // استرجاع الافتراضي فعلًا: لا موديل مخصص، ولا
                      // مزوّد مغيَّر، ولا موديل قسم مغيَّر.
                      _customAssign.remove(d.id);
                      _assign.remove(d.id);
                      _deptModel.remove(d.id);
                    } else {
                      _customAssign.remove(d.id);
                      _assign[d.id] = ProviderKind.values
                          .firstWhere((k) => k.name == v);
                    }
                  }),
                  itemBuilder: (ctx) => [
                    for (final k in ProviderKind.values)
                      PopupMenuItem(
                        value: k.name,
                        child: Text(providerShort(k),
                            style:
                                const TextStyle(fontSize: 12.5, color: kText)),
                      ),
                    for (final c in _customs)
                      PopupMenuItem(
                        value: 'custom:${c.id}',
                        child: Text(c.name,
                            style:
                                const TextStyle(fontSize: 12.5, color: kAccent)),
                      ),
                    if (_customAssign.containsKey(d.id) ||
                        (_assign[d.id] != null &&
                            _assign[d.id] != d.defaultProvider) ||
                        _deptModel.containsKey(d.id))
                      PopupMenuItem(
                        value: 'default',
                        child: Text(tr('استرجاع الافتراضي'),
                            style: TextStyle(fontSize: 12, color: kDim)),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F151C),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kLine),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          _customAssign[d.id] != null
                              ? (_customs
                                      .where((c) => c.id == _customAssign[d.id])
                                      .map((c) => c.name)
                                      .firstOrNull ??
                                  tr('موديل'))
                              : providerShort(
                                  _assign[d.id] ?? d.defaultProvider),
                          style: const TextStyle(
                              fontSize: 12.5, color: kText)),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more_rounded,
                          size: 16, color: kDim),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 18),
        _SectionHead(tr('مفاتيح الاحتياط')),
        _Card(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Text(
                tr('تُستعمل تلقائيًّا بعد أن يرد مزوّدك بـ429، بلا أي إعداد آخر. اتركها فارغة إن لم تردها.'),
                style: TextStyle(fontSize: 11, color: kDim, height: 1.6)),
          ),
          _FallbackRow(
            name: 'Cloudflare Workers AI',
            ready: _cfToken.text.trim().isNotEmpty &&
                _cfAccount.text.trim().isNotEmpty,
            children: [
              TextField(
                controller: _cfToken,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontSize: 13),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: tr('مفتاح Cloudflare (API token)'),
                    hintText: 'cf-token…'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cfAccount,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontSize: 13),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: tr('Account ID (أو الصق العنوان كاملًا)'),
                    hintText: tr('مثال: معرّف حسابك في Cloudflare')),
              ),
            ],
          ),
          _FallbackRow(
            name: 'Z.AI GLM',
            ready: _zaiKey.text.trim().isNotEmpty,
            children: [
              TextField(
                controller: _zaiKey,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontSize: 13),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: tr('مفتاح Z.AI'), hintText: 'zai-…'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
                tr('OVH يعمل بلا مفتاح ولا يحتاج أي شيء منك. اضغط «حفظ» بعد اللصق.'),
                style: TextStyle(fontSize: 11, color: kDim, height: 1.6)),
          ),
        ]),
        ],
        if (_tab == 2) ...[
        _SectionHead(tr('اللغة')),
        _Card(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(tr('لغة الواجهة'),
                      style: TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600)),
                ),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'ar', label: Text(tr('العربية'))),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {_lang},
                  // اللغة تسري فورًا: تُكتب وتُحفظ بمجرد الاختيار، بلا زر حفظ.
                  // بقية الإعدادات تبقى على زر «احفظ» كما هي.
                  onSelectionChanged: (v) => _pickLanguage(v.first),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text(tr('تسري فورًا: بمجرد اختيار اللغة تتبدّل الواجهة ويُحفظ الاختيار بلا زر حفظ. تبقى نصوص الأقسام ومطالباتها عربية، لأنها مكتوبة للعربي.'),
              style: TextStyle(fontSize: 11, color: kDim, height: 1.5),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        _SectionHead(tr('الصوت')),
        _Card(children: [
          SwitchListTile(
            value: _voice && !_muted,
            onChanged: _muted
                ? null
                : (v) => setState(() => _voice = v),
            title: Text(tr('اقرأ الأجوبة بصوت'),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            subtitle: Text(tr('بصوت الجهاز العربي. لا يُقرأ الكود — بل ملخّص قصير، ويُذكر أنه ملخّص.'),
              style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5),
            ),
          ),
          const Divider(height: 1),
          SwitchListTile(
            value: _muted,
            onChanged: (v) => setState(() => _muted = v),
            title: Text(tr('كتم كل الأصوات'),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            subtitle: Text(tr('يوقف القراءة فورًا، ويكتم أي صوت لاحق.'),
                style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5)),
          ),
        ]),
        const SizedBox(height: 18),
        _SectionHead(tr('المشاريع — تصدير واستيراد')),
        _ProjectsCard(
          projects: app.projects,
          onExport: _exportProject,
          onImport: _importProject,
          onRestore: _restoreFromGitHub,
        ),
        const SizedBox(height: 18),
        _SectionHead(tr('قفل التطبيق')),
        _Card(children: [
          SwitchListTile(
            dense: true,
            value: _lockOn,
            onChanged: (v) => v ? _setPin() : _askPinThenDisable(),
            title: Text(tr('قفل عند الفتح'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text(
                tr('رمز من أربعة أرقام، وبصمة إن وُجدت. لا حساب ولا خادم — كل شيء على هذا الجهاز.'),
                style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5)),
          ),
          if (_lockOn) ...[
            const Divider(height: 1),
            SwitchListTile(
              dense: true,
              value: _lockBio,
              onChanged: (v) async {
                await _lock.setBiometric(v);
                setState(() => _lockBio = v);
              },
              title: Text(tr('البصمة أيضًا'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              subtitle: Text(tr('إذا كان الهاتف يحتوي على بصمة مسجّلة.'),
                  style: TextStyle(fontSize: 11.5, color: kDim)),
            ),
            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: const Icon(Icons.pin_rounded, color: kDim),
              title: Text(tr('تغيير الرمز'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              onTap: _askPinThenSet,
            ),
          ],
        ]),
        const SizedBox(height: 18),
        _SectionHead(tr('مسح البيانات')),
        _Card(children: [
          ListTile(
            leading: const Icon(Icons.delete_forever_rounded, color: kRed),
            title: Text(tr('امسح كل البيانات'),
                style: TextStyle(fontSize: 13.5, color: kRed)),
            subtitle: Text(tr('يُمحى كل شيء من هذا الهاتف — لا توجد نسخة عندنا.'),
              style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5),
            ),
            onTap: _confirmDeleteAll,
          ),
        ]),
        const SizedBox(height: 18),
        _SectionHead(tr('عن التطبيق')),
        _Card(children: [
          ListTile(
            dense: true,
            title: Text(tr('الإصدار'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            trailing: Text('$kVersion · ${buildLine()}',
                style: TextStyle(fontSize: 11.5, color: kDim)),
          ),
          const Divider(height: 1),
          const Divider(height: 1),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Row(
              children: [
                Icon(Icons.vpn_key_outlined, size: 16, color: kAmber),
                SizedBox(width: 8),
                Text(tr('مفتاح التوقيع'),
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Text(
              tr('كل نسخة من هذا التطبيق تُوقَّع بمفتاح واحد اسمه مفتاح التوقيع. المفتاح محفوظ في مستودع العمل الخاص بك، وكلمة سرّه في أسرار GitHub لا في أي ملف. إذا ضاع المفتاح أو كلمة سرّه، رفض أندرويد تثبيت أي تحديث فوق النسخة المثبتة، ورفض Google Play أي رفع جديد — وتبقى النسخة القديمة كما هي إلى الأبد. والحل: لا تحذف مستودع العمل، ولا تحذف أسرار GitHub، واحتفظ بصلاحية الدخول إلى حسابك. وإذا نُشر التطبيق على Google Play مع «توقيع التطبيق من Google»، فتحتفظ Google بمفتاح التطبيق الأصلي، ويصبح مفتاحك مفتاح رفع فقط، ويمكن عندها إعادة ضبطه من Play Console إذا ضاع.'),
              style: TextStyle(fontSize: 11, color: kDim, height: 1.65),
            ),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.privacy_tip_outlined, color: kDim),
            title: Text(tr('سياسة الخصوصية'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text(tr('بالعربية والإنجليزية — تفتح في المتصفح.'),
                style: TextStyle(fontSize: 11.5, color: kDim)),
            trailing: const Icon(Icons.open_in_new_rounded, size: 16),
            onTap: () => launchUrl(
              Uri.parse(
                  'https://github.com/mandoobai-dev/galaxygaming-studio/blob/main/privacy/studio.html'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Text(tr('تراخيص الأصول المرفقة'),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          for (final e in assetLibrary)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${e.name} · ${e.provider}',
                        style: const TextStyle(fontSize: 11.5, color: kDim)),
                  ),
                  Text(e.licence,
                      style: const TextStyle(fontSize: 11, color: kAccent)),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Text(tr('Cairo — OFL 1.1 (خط الواجهة المضمّن) · Flutter · MIT (Flame) · Apache 2.0 لأيقونات Material — كل واحد مذكور بترخيصه بمكتبة الأصول.'),
              style: TextStyle(fontSize: 10.5, color: Color(0xFF5B6673), height: 1.6),
            ),
          ),
        ]),
        ],
      ],
    ),
    if (dirty)
      PositionedDirectional(
        start: 16, end: 16, bottom: 14,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAccent.withValues(alpha: 0.5))),
          child: Row(children: [
            Expanded(child: Text(tr('تغييرات غير محفوظة'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
            TextButton(onPressed: _discard, child: Text(tr('تراجع'))),
            // حدّ أدنى صريح: ثيم FilledButton حدّه Size.fromHeight(52)
            // (عرض لا نهائي للأزرار كاملة العرض)، وداخل Row بلا حدّ
            // عرض يكسر التخطيط ويظهر مربعًا فارغًا حاجبًا (studio-79).
            FilledButton.icon(onPressed: _save,
                style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44)),
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(tr('احفظ'))),
          ]),
        ),
      ),
    ]);
  }
}

class _ProviderCard extends StatelessWidget {
  final ProviderKind kind;
  final TextEditingController keyCtrl;
  final TextEditingController modelCtrl;
  final TextEditingController baseCtrl;
  final TextEditingController capCtrl;
  final bool reveal;
  final bool checking;
  final UsageEntry usage;
  final int? remaining;
  final String quotaNote;
  final VoidCallback onReveal;
  final VoidCallback onCheck;

  const _ProviderCard({
    required this.kind,
    required this.keyCtrl,
    required this.modelCtrl,
    required this.baseCtrl,
    required this.capCtrl,
    required this.reveal,
    required this.checking,
    required this.usage,
    required this.remaining,
    required this.quotaNote,
    required this.onReveal,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) {
    final note = providerFreeNote(kind);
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
                child: Text(providerLabel(kind),
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w700)),
              ),
              TextButton(
                onPressed: checking ? null : onCheck,
                child: checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('تحقّق')),
              ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kAmber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kAmber.withValues(alpha: 0.35)),
              ),
              child: Text(note,
                  style: const TextStyle(fontSize: 11.5, color: kAmber, height: 1.6)),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: keyCtrl,
            obscureText: !reveal,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: tr('المفتاح'),
              hintText: providerKeyHint(kind),
              suffixIcon: IconButton(
                onPressed: onReveal,
                icon: Icon(
                    reveal
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: modelCtrl,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: tr('الموديل'),
              hintText: providerDefaultModel(kind).isEmpty
                  ? tr('اسم الموديل')
                  : providerDefaultModel(kind),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: capCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: tr('سقف اليوم'),
                    hintText: tr('مثال 50'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  remaining == null
                      ? tr('اليوم: ${usage.calls} طلب · الكم المتبقي غير معروف (المزوّد لم يعلنه)')
                      : tr('اليوم: ${usage.calls} · باقي $remaining عند المزوّد'),
                  style: const TextStyle(fontSize: 11.5, color: kDim, height: 1.5),
                ),
              ),
            ],
          ),
          if (quotaNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(quotaNote,
                style: const TextStyle(fontSize: 11.5, color: kGreen)),
          ],
          if (usage.lastError.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr('آخر رفض من المزوّد: ${usage.lastError}'),
                style: const TextStyle(fontSize: 11, color: kRed, height: 1.5)),
          ],
          if (kind == ProviderKind.custom) ...[
            const SizedBox(height: 10),
            TextField(
              controller: baseCtrl,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: tr('العنوان (OpenAI-compatible)'),
                hintText: providerDefaultBase(kind).isEmpty
                    ? 'https://.../v1'
                    : providerDefaultBase(kind),
              ),
            ),
            const SizedBox(height: 8),
            Text(tr('هذه الخانة لأي خدمة تتحدث صيغة OpenAI نفسها: اسم تختاره أنت، وعنوان، ومفتاح، ومعرّف الموديل. وإذا لم يتوفر لديك مزوّد، يعمل القسم بنسخة تجريبية.'),
              style: const TextStyle(fontSize: 11, color: kDim, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }
}

class _GitHubCard extends StatelessWidget {
  final TextEditingController tokenCtrl;
  final TextEditingController repoCtrl;
  final TextEditingController workCtrl;
  final bool privateRepo;
  final bool reveal;
  final bool checking;
  final String status;
  final VoidCallback onReveal;
  final ValueChanged<bool> onPrivate;
  final VoidCallback onCheck;

  const _GitHubCard({
    required this.tokenCtrl,
    required this.repoCtrl,
    required this.workCtrl,
    required this.privateRepo,
    required this.reveal,
    required this.checking,
    required this.status,
    required this.onReveal,
    required this.onPrivate,
    required this.onCheck,
  });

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
                child: Text(tr('GitHub — بناء APK'),
                    style:
                        TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
              ),
              TextButton(
                onPressed: checking ? null : onCheck,
                child: checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('تحقّق')),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(tr('التوكن يفتح للمطبيق مستودعين: مستودع الكود العام، ومستودع أعمالك الخاص. ' 'أعطه أضيق صلاحية تكفي: Contents و Actions و Workflows على المستودعين.'),
            style: TextStyle(fontSize: 11.5, color: kDim, height: 1.6),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: tokenCtrl,
            obscureText: !reveal,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: tr('التوكن (PAT)'),
              hintText: 'github_pat_...',
              suffixIcon: IconButton(
                onPressed: onReveal,
                icon: Icon(
                    reveal
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: repoCtrl,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: tr('مستودع الكود (عام)'),
              hintText: 'owner/repo',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: workCtrl,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              labelText: tr('مستودع أعمالك (خاص)'),
              hintText: tr('اتركه فارغًا ليُشتق تلقائيًا: owner/repo-work'),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(tr('مشاريعك وألعابك تُكتب هنا فقط، وهذا المستودع خاص دائمًا. إن تركته فارغًا اشتُق من مستودع الكود الذي أدخلته: owner/repo-work. وإن تعذّر الوصول إليه أو إنشاءه، يتوقف ويقول السبب والاسم الصحيح على الشاشة.'),
              style: TextStyle(fontSize: 11, color: kDim, height: 1.5),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(tr('مستودع خاص'), style: TextStyle(fontSize: 13)),
                    SizedBox(height: 3),
                    Text(tr('العام: دقائق Actions مجانية بلا حد. والخاص: تُخصم من رصيد حسابك الشهري (١٢ دولارًا على الخطة المجانية).'),
                      style: TextStyle(fontSize: 11, color: kDim, height: 1.5),
                    ),
                  ],
                ),
              ),
              Switch(value: privateRepo, onChanged: onPrivate),
            ],
          ),
          if (status.isNotEmpty)
            Text(status,
                style: const TextStyle(fontSize: 11.5, color: kAccent, height: 1.6)),
        ],
      ),
    );
  }
}


class _SectionHead extends StatelessWidget {
  final String text;
  const _SectionHead(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      );
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});
  @override
  Widget build(BuildContext context) => Material(
        color: kCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: kLine),
        ),
        child: Column(children: children),
      );
}

class _ProjectsCard extends StatelessWidget {
  final List<Project> projects;
  final Future<void> Function(Project) onExport;
  final Future<void> Function() onImport;
  final Future<void> Function() onRestore;
  const _ProjectsCard(
      {required this.projects,
      required this.onExport,
      required this.onImport,
      required this.onRestore});

  @override
  Widget build(BuildContext context) {
    return _Card(children: [
      if (projects.isEmpty)
        ListTile(
          dense: true,
          title: Text(tr('لا توجد مشاريع بعد'),
              style: TextStyle(fontSize: 12.5, color: kDim)),
        ),
      for (final p in projects)
        ListTile(
          dense: true,
          title: Text(p.title, style: const TextStyle(fontSize: 13)),
          subtitle: Text(tr('${p.doneCount}/٥ أقسام'),
              style: const TextStyle(fontSize: 11, color: kDim)),
          trailing: TextButton(
            onPressed: () => onExport(p),
            child: Text(tr('انسخ JSON'), style: TextStyle(fontSize: 11.5)),
          ),
        ),
      const Divider(height: 1),
      ListTile(
        leading: const Icon(Icons.cloud_download_outlined, size: 18, color: kDim),
        title: Text(tr('استرجع من GitHub'),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(tr('يقرأ المشاريع المحفوظة في مستودعك ويسترجعها إلى هاتفك'),
            style: TextStyle(fontSize: 11.5, color: kDim)),
        onTap: onRestore,
      ),
      const Divider(height: 1),
      ListTile(
        leading: const Icon(Icons.file_download_outlined, size: 18, color: kDim),
        title: Text(tr('استورد مشروعًا'),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(tr('الصق نص مشروع صدّرته من قبل'),
            style: TextStyle(fontSize: 11.5, color: kDim)),
        onTap: onImport,
      ),
    ]);
  }
}


/// صف مزوّد احتياطي: اسمه، حالته بصدق، وخانته أو خاناته.
class _FallbackRow extends StatelessWidget {
  final String name;
  final bool ready;
  final List<Widget> children;
  const _FallbackRow(
      {required this.name, required this.ready, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (ready ? kGreen : kDim).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(ready ? tr('جاهز') : tr('ناقص مفتاح'),
                    style: TextStyle(
                        fontSize: 10.5, color: ready ? kGreen : kDim)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}
