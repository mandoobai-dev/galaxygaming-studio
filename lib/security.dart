/// فحوص العنوان الذي يدخله المستخدم للمزوّد.
///
/// Play يسأل: «هل البيانات مشفّرة أثناء النقل؟». الجواب الصادق لا يكون نعم
/// إذا كان التطبيق يقبل http:// — لذلك نرفض أي عنوان غير https من الأصل.
library;

/// يعيد سبب الرفض، أو null إذا كان العنوان مقبولًا.
String? baseUrlProblem(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return 'العنوان مطلوب.';
  final uri = Uri.tryParse(t);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return 'العنوان غير صالح — اكتبه كاملًا، مثل https://api.example.com/v1';
  }
  if (uri.scheme != 'https') {
    return 'المقبول https فقط. العنوان الحالي يبدأ بـ${uri.scheme}://، وده معناه إن المفتاح والمحادثات بتمشي غير مشفّرة.';
  }
  if (uri.userInfo.isNotEmpty) {
    return 'أزل اسم المستخدم وكلمة المرور من العنوان.';
  }
  return null;
}

/// هل العنوان آمن للاستخدام؟
bool isSecureBaseUrl(String raw) => baseUrlProblem(raw) == null;
