import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../github.dart';
import '../l10n.dart';
import '../theme.dart';

/// عارض كود مستقل: قائمة ملفات قابلة للبحث، ملف واحد كل مرة،
/// أرقام أسطر، نسخ ملف أو الكل. الكود LTR دائمًا ولو الواجهة عربية.
/// عرض فقط — لا يعدّل المخرجات ولا يمس منطق البناء.
class CodeViewerPage extends StatefulWidget {
  final String title;
  final String output;
  const CodeViewerPage({super.key, required this.title, required this.output});

  @override
  State<CodeViewerPage> createState() => _CodeViewerPageState();
}

class _CodeViewerPageState extends State<CodeViewerPage> {
  late final List<CodeFile> _files;
  int _index = 0;
  String _query = '';
  double _fontSize = 12.5;

  @override
  void initState() {
    super.initState();
    final parsed = parseCodeFiles(widget.output);
    _files = parsed.isEmpty
        ? [CodeFile(tr('المخرجات كاملة'), widget.output)]
        : parsed;
  }

  List<int> get _visible {
    final q = _query.trim().toLowerCase();
    return [
      for (var i = 0; i < _files.length; i++)
        if (q.isEmpty ||
            _files[i].path.toLowerCase().contains(q) ||
            _files[i].body.toLowerCase().contains(q))
          i,
    ];
  }

  Future<void> _copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  String get _allText => [
        for (final f in _files) '### ${f.path}\n```dart\n${f.body}\n```',
      ].join('\n\n');

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final current = visible.contains(_index)
        ? _index
        : (visible.isEmpty ? -1 : visible.first);
    final file = current < 0 ? null : _files[current];
    final lines = file == null ? const <String>[] : file.body.split('\n');
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: tr('تصغير الخط'),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize - 1).clamp(10, 18)),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: tr('تكبير الخط'),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize + 1).clamp(10, 18)),
            icon: const Icon(Icons.text_increase_rounded),
          ),
          IconButton(
            tooltip: tr('انسخ الكل'),
            onPressed: () => _copy(_allText, tr('نُسخ الكود كله')),
            icon: const Icon(Icons.copy_all_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('ابحث في الملفات والكود'),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: visible.isEmpty
                ? Center(
                    child: Text(tr('لا ملف يطابق البحث'),
                        style: const TextStyle(color: kDim, fontSize: 12.5)))
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final idx = visible[i];
                      final selected = idx == current;
                      return ChoiceChip(
                        selected: selected,
                        onSelected: (_) => setState(() => _index = idx),
                        label: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(_files[idx].path,
                              style: const TextStyle(fontSize: 12)),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: file == null
                ? const SizedBox.shrink()
                : Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F151C),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kLine),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding:
                              const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${file.path} · ${lines.length}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: kDim,
                                        fontFamily: 'monospace'),
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    _copy(file.body, tr('نُسخ الملف')),
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: Text(tr('انسخ الملف')),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: SelectableText.rich(
                                  TextSpan(children: [
                                    for (var i = 0; i < lines.length; i++) ...[
                                      TextSpan(
                                        text:
                                            '${(i + 1).toString().padLeft(4)}  ',
                                        style: TextStyle(
                                            color: kDim.withValues(alpha: 0.65),
                                            fontSize: _fontSize,
                                            fontFamily: 'monospace',
                                            height: 1.55),
                                      ),
                                      TextSpan(
                                        text: '${lines[i]}\n',
                                        style: TextStyle(
                                            color: kText,
                                            fontSize: _fontSize,
                                            fontFamily: 'monospace',
                                            height: 1.55),
                                      ),
                                    ],
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
