/// فحوص العنوان الذي يدخله المستخدم للمزوّد.
///
/// Play يسأل: «هل البيانات مشفّرة أثناء النقل؟». الجواب الصادق لا يكون نعم
/// إذا كان التطبيق يقبل http:// — لذلك نرفض أي عنوان غير https من الأصل.
library;

import 'l10n.dart';

/// يعيد سبب الرفض، أو null إذا كان العنوان مقبولًا.
String? baseUrlProblem(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return tr('العنوان مطلوب.');
  final uri = Uri.tryParse(t);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return tr('العنوان غير صالح — اكتبه كاملًا، مثل https://api.example.com/v1');
  }
  if (uri.scheme != 'https') {
    return tr('المقبول https فقط. العنوان الحالي يبدأ بـ${uri.scheme}://، وهذا يعني أن المفتاح والمحادثات تنتقل غير مشفّرة.');
  }
  if (uri.userInfo.isNotEmpty) {
    return tr('أزل اسم المستخدم وكلمة المرور من العنوان.');
  }
  return null;
}

/// هل العنوان آمن للاستخدام؟
bool isSecureBaseUrl(String raw) => baseUrlProblem(raw) == null;

/// إخفاء أي مفتاح قد يظهر في نص جاي من المزوّد أو من سجل.
///
/// سبب وجوده: رسائل المزوّدين أحيانًا بترجّع المفتاح نفسه داخل الخطأ،
/// ومركز التشغيل بيعرض النص الأصلي — فبينكشف المفتاح بصورة أو بنسخ.
/// نستبدل المفاتيح المضبوطة نفسها، وأي نص يشبه مفتاحًا معروف الشكل.
String redactSecrets(String text, {Iterable<String> secrets = const []}) {
  var out = text;
  for (final raw in secrets) {
    final k = raw.trim();
    if (k.length < 8) continue;
    out = out.replaceAll(k, '•••');
  }
  out = out.replaceAll(RegExp(r'\b(?:sk|rk|pk)-[A-Za-z0-9_\-]{12,}'), '•••');
  out = out.replaceAll(RegExp(r'\bAIza[0-9A-Za-z_\-]{20,}'), '•••');
  out = out.replaceAll(RegExp(r'\bgh[pousr]_[A-Za-z0-9]{20,}'), '•••');
  out = out.replaceAll(RegExp(r'\bgithub_pat_[A-Za-z0-9_]{20,}'), '•••');
  out = out.replaceAll(RegExp(r'\bgsk_[A-Za-z0-9]{20,}'), '•••');
  out = out.replaceAll(RegExp(r'\bxai-[A-Za-z0-9]{16,}'), '•••');
  out = out.replaceAll(RegExp(r'\bxox[baprs]-[A-Za-z0-9\-]{10,}'), '•••');
  // Z.AI: معرّف سداسي عشري ثم نقطة ثم سر.
  out = out.replaceAll(
      RegExp(r'\b[0-9a-fA-F]{32}\.[A-Za-z0-9_\-]{10,}\b'), '•••');
  out = out.replaceAll(
      RegExp(r'\b[Bb]earer\s+[A-Za-z0-9._\-]{12,}'), 'Bearer •••');
  // ترويسات مفاتيح كما قد تظهر في سجل أو رسالة: x-api-key / x-goog-api-key.
  out = out.replaceAllMapped(
      RegExp(r'\b(x-(?:api-key|goog-api-key)\s*[:=]\s*)\S+',
          caseSensitive: false),
      (m) => '${m.group(1)}•••');
  // مفتاح داخل رابط أو أول النص: ?key=… أو &api_key=… أو &token=… إلخ.
  out = out.replaceAllMapped(
      RegExp(r'((?:^|[\s?&])(?:key|api[_-]?key|access[_-]?token|token|secret)=)[^&\s\x22\x27]+',
          caseSensitive: false),
      (m) => '${m.group(1)}•••');
  // اسم مستخدم وكلمة مرور داخل رابط.
  out = out.replaceAllMapped(
      RegExp(r'(https?://)[^/@\s:]+:[^/@\s]+@'), (m) => '${m.group(1)}•••@');
  // حقول JSON تحمل سرًّا: "apiKey": "…" / "token": "…" / "key": "…" إلخ.
  out = out.replaceAllMapped(
      RegExp(
          r'("(?:api[_-]?key|apikey|access[_-]?token|token|secret|password|cfToken|zaiKey)"\s*:\s*")[^"]*(")',
          caseSensitive: false),
      (m) => '${m.group(1)}•••${m.group(2)}');
  return out;
}
