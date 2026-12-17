/// نسخة الويب/اللقطات: ذاكرة فقط (لا تعيش بعد إعادة التحميل — حدّ معلن).
class AppStore {
  static Map<String, dynamic> _memory = <String, dynamic>{};

  static Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_memory);

  static Future<void> save(Map<String, dynamic> data) async {
    _memory = Map<String, dynamic>.from(data);
  }
}
