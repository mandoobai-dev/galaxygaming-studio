import 'package:flutter/material.dart';

import '../l10n.dart';
import '../main.dart';
import '../theme.dart';
import 'library_page.dart';
import 'limits_page.dart';

/// «عن الاستوديو»: الحدود ومكتبة الأصول والتراخيص في مكان واحد،
/// بدل تبويب رئيسي للحدود وزر مكتبة في الرئيسية. عرض وتنظيم فقط؛
/// المحتوى نفسه لم يتغيّر.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        Text(tr('عن الاستوديو'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            'Galaxy Gaming Studio',
            style: TextStyle(
                fontSize: 15, color: kAccent, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 2),
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            'Infinite Cosmos. Instant GG.',
            style: TextStyle(fontSize: 12.5, color: kDim),
          ),
        ),
        const SizedBox(height: 8),
        Text(buildLine(),
            style: const TextStyle(fontSize: 12.5, color: kDim)),
        const SizedBox(height: 18),
        _AboutSection(
          icon: Icons.rule_rounded,
          title: tr('الحدود'),
          initiallyExpanded: true,
          child: const LimitsPage(embedded: true),
        ),
        const SizedBox(height: 12),
        _AboutSection(
          icon: Icons.inventory_2_outlined,
          title: tr('مكتبة الأصول وتراخيصها'),
          initiallyExpanded: false,
          child: const LibraryPage(embedded: true),
        ),
      ],
    );
  }
}

class _AboutSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool initiallyExpanded;
  final Widget child;
  const _AboutSection({
    required this.icon,
    required this.title,
    required this.initiallyExpanded,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: Icon(icon, color: kAccent),
        title: Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        children: [child],
      ),
    );
  }
}
