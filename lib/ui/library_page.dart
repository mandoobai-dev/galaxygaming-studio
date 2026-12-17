import 'package:flutter/material.dart';

import '../library.dart';
import '../theme.dart';
import '../l10n.dart';

class LibraryPage extends StatelessWidget {
  /// داخل «عن الاستوديو» تُعرض بلا هيكل ولا شريط عنوان مكرر.
  final bool embedded;
  const LibraryPage({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kLine),
            ),
            child: Text(tr('كل أصل هنا انقرأ ترخيصه من صفحة مصدره: هل التجاري مسموح، وهل النسب مطلوب. ' 'أي أصل لم يُقرأ ترخيصه لا يُدرَج في المكتبة — النقص أهون من الخطأ. ' 'تطّلع أقسام الفن والصوت على هذه اللائحة وتسمّي منها أصولًا حقيقية.'),
              style: TextStyle(fontSize: 12, color: kDim, height: 1.6),
            ),
          ),
          const SizedBox(height: 18),
          for (final cat in AssetCategory.values) ...[
            Text(assetCategoryLabel(cat),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final e in libraryFor(cat)) ...[
              _AssetCard(entry: e),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 14),
          ],
    ];
    if (embedded) {
      return Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children);
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('مكتبة الأصول'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: children,
      ),
    );
  }
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.entry});
  final AssetEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr(entry.name),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: kAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(tr(entry.licence),
                    style: const TextStyle(fontSize: 12, color: kAccent)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(entry.licenceLineUi,
              style: const TextStyle(fontSize: 12, color: kDim, height: 1.5)),
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr(entry.note),
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF8A96A3), height: 1.5)),
          ],
          const SizedBox(height: 8),
          SelectableText(entry.url,
              style: const TextStyle(fontSize: 12, color: kDim)),
        ],
      ),
    );
  }
}
