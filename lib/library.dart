import 'l10n.dart';
/// مكتبة أصول مختارة. كل سطر هنا انقرأ ترخيصه من صفحة المصدر نفسها،
/// وأي أصل ما انقرأ ترخيصه ما بينحط بالمكتبة.
enum AssetCategory { models3d, audio, art2d, fonts, templates }

String assetCategoryLabel(AssetCategory c) => switch (c) {
      AssetCategory.models3d => tr('موديلات وبيئات 3D'),
      AssetCategory.audio => tr('مؤثرات وموسيقى'),
      AssetCategory.art2d => tr('فن 2D وأيقونات وواجهات'),
      AssetCategory.fonts => tr('خطوط، ومنها عربية'),
      AssetCategory.templates => tr('قوالب ومحرّكات'),
    };

class AssetEntry {
  final String name;
  final String provider;
  final String url;
  final String licence;
  final bool commercial;
  final bool attribution;
  final String note;
  final AssetCategory category;

  const AssetEntry({
    required this.name,
    required this.provider,
    required this.url,
    required this.licence,
    required this.commercial,
    required this.attribution,
    required this.category,
    this.note = '',
  });

  String get licenceLine =>
      '$licence · ${commercial ? 'استخدام تجاري مسموح' : 'تجاري ممنوع'} · ${attribution ? 'نسب المؤلف مطلوب' : 'بلا نسب'}'; // l10n:content

  /// نفس السطر للواجهة: يُترجم إلى الإنجليزية عند اختيارها.
  String get licenceLineUi =>
      '$licence · ${tr(commercial ? 'استخدام تجاري مسموح' : 'تجاري ممنوع')} · '
      '${tr(attribution ? 'نسب المؤلف مطلوب' : 'بلا نسب')}';
}

const List<AssetEntry> assetLibrary = [
  // ── 3D ─────────────────────────────────────────────────────────────
  AssetEntry(
    // l10n:data
    name: 'KayKit — حزم شخصيات وبيئات',
    provider: 'KayKit',
    url: 'https://kaylousberg.itch.io/kaykit-adventurers',
    licence: 'CC0',
    commercial: true,
    attribution: false,
    category: AssetCategory.models3d,
    // l10n:data
    note: 'الصفحة تقول بالحرف: مجاني للاستخدام الشخصي والتجاري، بلا نسب، CC0. صيغ FBX و GLTF.',
  ),
  AssetEntry(
    // l10n:data
    name: 'Kenney — أصول 3D',
    provider: 'Kenney',
    url: 'https://kenney.nl/assets?q=3d',
    licence: 'CC0',
    commercial: true,
    attribution: false,
    category: AssetCategory.models3d,
    // l10n:data
    note: 'صفحة الدعم: كل أصول kenney.nl ملك عام CC0، والنسب غير مطلوب.',
  ),
  // ── 2D / واجهات ────────────────────────────────────────────────────
  AssetEntry(
    // l10n:data
    name: 'Kenney UI Pack (٤٣٠ أصلاً)',
    provider: 'Kenney',
    url: 'https://kenney.nl/assets/ui-pack',
    licence: 'CC0',
    commercial: true,
    attribution: false,
    category: AssetCategory.art2d,
    // l10n:data
    note: 'أزرار ولوحات وشرائح جاهزة؛ صفحة الأصل مكتوب عليها CC0 License.',
  ),
  AssetEntry(
    name: 'Game-icons.net',
    provider: 'Game-icons.net',
    url: 'https://game-icons.net/about.html',
    licence: 'CC BY 3.0',
    commercial: true,
    attribution: true,
    category: AssetCategory.art2d,
    // l10n:data
    note: 'آلاف الأيقونات؛ النسب مطلوب بصيغة «Icons made by …».',
  ),
  AssetEntry(
    name: 'Lucide Icons',
    provider: 'Lucide',
    url: 'https://lucide.dev/license',
    licence: 'ISC',
    commercial: true,
    attribution: true,
    category: AssetCategory.art2d,
    // l10n:data
    note: 'أيقونات خطية نظيفة؛ ISC يتطلّب إبقاء نص الترخيص.',
  ),
  AssetEntry(
    name: 'Material Icons / Symbols',
    provider: 'Google',
    url: 'https://fonts.google.com/specimen/Material+Icons/license',
    licence: 'Apache 2.0',
    commercial: true,
    attribution: false,
    category: AssetCategory.art2d,
    // l10n:data
    note: 'مدمجة أصلاً في Flutter؛ الترخيص Apache 2.0.',
  ),
  // ── صوت ────────────────────────────────────────────────────────────
  AssetEntry(
    // l10n:data
    name: 'Kenney — مؤثرات صوتية',
    provider: 'Kenney',
    url: 'https://kenney.nl/assets?q=audio',
    licence: 'CC0',
    commercial: true,
    attribution: false,
    category: AssetCategory.audio,
    // l10n:data
    note: 'مؤثرات قصيرة جاهزة؛ نفس سياسة الموقع CC0.',
  ),
  AssetEntry(
    // l10n:data
    name: 'OpenGameArt — مجموعة CC0',
    provider: 'OpenGameArt',
    url: 'https://opengameart.org/content/cc0-music-0',
    // l10n:data
    licence: 'CC0 (لكل أصل رخصته)',
    commercial: true,
    attribution: false,
    category: AssetCategory.audio,
    // l10n:data
    note: 'الترخيص لكل أصل على صفحته — يجب التأكد منه قبل الاستخدام؛ وهناك أصناف CC-BY كذلك.',
  ),
  AssetEntry(
    // l10n:data
    name: 'Freesound — أصوات CC0',
    provider: 'Freesound',
    url: 'https://freesound.org/help/faq/',
    // l10n:data
    licence: 'CC0 (مع فلتر CC-BY)',
    commercial: true,
    attribution: false,
    category: AssetCategory.audio,
    // l10n:data
    note: 'فلتر الرخصة موجود بالبحث؛ CC0 بلا نسب، CC-BY بنسب.',
  ),
  // ── خطوط ───────────────────────────────────────────────────────────
  AssetEntry(
    name: 'Cairo',
    provider: 'Google Fonts',
    url: 'https://fonts.google.com/specimen/Cairo',
    licence: 'OFL 1.1',
    commercial: true,
    attribution: false,
    category: AssetCategory.fonts,
    // l10n:data
    note: 'خط عربي حديث بلا حواف زخرفية (sans-serif)، مناسب للواجهات والأرقام.',
  ),
  AssetEntry(
    name: 'Tajawal',
    provider: 'Google Fonts',
    url: 'https://fonts.google.com/specimen/Tajawal',
    licence: 'OFL 1.1',
    commercial: true,
    attribution: false,
    category: AssetCategory.fonts,
    // l10n:data
    note: 'خط عربي هندسي واضح، أوزانه متعددة.',
  ),
  AssetEntry(
    name: 'Noto Naskh Arabic',
    provider: 'Google Fonts',
    url: 'https://fonts.google.com/specimen/Noto+Naskh+Arabic',
    licence: 'OFL 1.1',
    commercial: true,
    attribution: false,
    category: AssetCategory.fonts,
    // l10n:data
    note: 'نسخ تقليدي، مناسب للنصوص الطويلة.',
  ),
  // ── قوالب ──────────────────────────────────────────────────────────
  AssetEntry(
    name: 'Flame Engine',
    provider: 'Flame',
    url: 'https://github.com/flame-engine/flame/blob/main/LICENSE',
    licence: 'MIT',
    commercial: true,
    attribution: true,
    category: AssetCategory.templates,
    // l10n:data
    note: 'محرّك ألعاب 2D لـFlutter؛ MIT يتطلّب إبقاء نص الترخيص.',
  ),
];

List<AssetEntry> libraryFor(AssetCategory c) =>
    assetLibrary.where((e) => e.category == c).toList();

/// نص بينحط بمطالبة القسم، بلائحة الأصول المسموحة وترخيصها.
String libraryPrompt(List<AssetCategory> cats) {
  final b = StringBuffer();
  // l10n:content
  b.writeln('مكتبة الأصول المتاحة (استخدم أسماء من هذه القائمة فقط):');
  for (final c in cats) {
    for (final e in libraryFor(c)) {
      b.writeln('- ${e.name} (${e.provider}) — ${e.licenceLine}');
    }
  }
  b.writeln(
      // l10n:content
      'إن احتجت أصلًا غير موجود في القائمة، قل صراحة «غير موجود في المكتبة»، ولا تخترع مصدرًا ولا رابطًا.');
  return b.toString();
}
