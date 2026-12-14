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
    return tr('المقبول https فقط. العنوان الحالي يبدأ بـ${uri.scheme}://، وده معناه إن المفتاح والمحادثات بتمشي غير مشفّرة.');
  }
  if (uri.userInfo.isNotEmpty) {
    return tr('أزل اسم المستخدم وكلمة المرور من العنوان.');
  }
  return null;
}

/// هل العنوان آمن للاستخدام؟
bool isSecureBaseUrl(String raw) => baseUrlProblem(raw) == null;
