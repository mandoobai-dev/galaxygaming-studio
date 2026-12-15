import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'model.dart';
import 'l10n.dart';

class HttpResult {
  final int status;
  final String body;
  final String location;
  const HttpResult(this.status, this.body, {this.location = ''});
}

/// أي شيء بيوصل الشبكة. الاختبارات بتحط نسخة وهمية مكانه.
abstract class Transport {
  Future<HttpResult> post(String url, Map<String, String> headers, String body);
  Future<HttpResult> get(String url, Map<String, String> headers);
  Future<HttpResult> patch(String url, Map<String, String> headers, String body);

  /// PUT — تستخدمه Contents API عند أول كتابة في مستودع فاضي.
  Future<HttpResult> put(String url, Map<String, String> headers, String body);

  /// طلب واحد بلا متابعة تحويلات — لازم عشان روابط GitHub الموقّعة،
  /// اللي بترفض الهيدرز لو انبعتت مع التحويل.
  Future<HttpResult> getOnce(String url, Map<String, String> headers);
}

class IoTransport implements Transport {
  final Duration timeout;
  IoTransport({this.timeout = const Duration(seconds: 120)});

  HttpClient _open() =>
      HttpClient()..connectionTimeout = const Duration(seconds: 25);

  /// حارس النقل: لا نرسل مفتاحًا أو محادثة على http غير مشفّر.
  void _requireSecure(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw ApiException(
          tr('يجب أن يكون الاتصال https. العنوان الحالي: ${uri?.scheme ?? '?'}:// — ' 'ولا يُرسل المفتاح على اتصال غير مشفّر.'));
    }
  }

  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    _requireSecure(url);
    _requireSecure(url);
    _requireSecure(url);
    _requireSecure(url);
    _requireSecure(url);
    final client = _open();
    try {
      final req = await client.postUrl(Uri.parse(url)).timeout(timeout);
      headers.forEach((k, v) => req.headers.set(k, v));
      final bytes = utf8.encode(body);
      req.headers.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      return HttpResult(res.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(timeout);
      req.followRedirects = false;
      headers.forEach((k, v) => req.headers.set(k, v));
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      final loc = res.headers.value('location') ?? '';
      return HttpResult(res.statusCode, text, location: loc);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<HttpResult> patch(
      String url, Map<String, String> headers, String body) async {
    final client = _open();
    try {
      final req = await client.patchUrl(Uri.parse(url)).timeout(timeout);
      headers.forEach((k, v) => req.headers.set(k, v));
      final bytes = utf8.encode(body);
      req.headers.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      return HttpResult(res.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }

  @override
  @override
  Future<HttpResult> put(
      String url, Map<String, String> headers, String body) async {
    final client = _open();
    try {
      final req = await client.putUrl(Uri.parse(url)).timeout(timeout);
      headers.forEach((k, v) => req.headers.set(k, v));
      final bytes = utf8.encode(body);
      req.headers.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      return HttpResult(res.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async {
    final client = _open();
    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(timeout);
      headers.forEach((k, v) => req.headers.set(k, v));
      final res = await req.close().timeout(timeout);
      final text = await res.transform(utf8.decoder).join().timeout(timeout);
      return HttpResult(res.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }
}

class ApiRequest {
  final String url;
  final Map<String, String> headers;
  final String body;
  const ApiRequest(this.url, this.headers, this.body);
}

/// رسالة عربية واضحة من كود الحالة — ويُحفظ الكود والنص الأصلي تحتها.
String plainProviderError(int status) {
  if (status == 401 || status == 403) {
    return tr('المفتاح غير صحيح، أو لا يملك صلاحية على هذا الموديل.');
  }
  if (status == 402) return tr('المزوّد يطلب رصيدًا — انتهى الرصيد أو رُفضت البطاقة.');
  if (status == 404) return tr('الموديل أو العنوان غير موجود. راجع اسم الموديل.');
  if (status == 413) return tr('الطلب أكبر من المسموح. أزل ملفًا أو اختصر التوجيه.');
  if (status == 429) {
    return tr('انتهى رصيدك اليومي عند هذا المزوّد، أو أنه يحدّ عدد الطلبات. أعد المحاولة بعد قليل أو بدّل المزوّد.');
  }
  if (status >= 500) return tr('خدمة المزوّد متوقفة الآن. أعد المحاولة بعد دقائق.');
  return tr('لم ينجح الطلب عند المزوّد.');
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message, {this.raw = ''});

  /// النص الأصلي من المزوّد — بينعرض تحت الرسالة العربية لما يحتاجه.
  final String raw;
  @override
  String toString() => message;
}

/// مرفق بينبعت مع الطلب: صورة أو مقطع صوتي، بصيغة base64.
class MediaPart {
  final String mimeType;
  final String base64;
  final String label;
  const MediaPart(this.mimeType, this.base64, this.label);
}

/// المزوّدين اللي بيقرو صورة مرفقة.
bool providerReadsImages(ProviderKind k) =>
    k == ProviderKind.anthropic ||
    k == ProviderKind.gemini ||
    k == ProviderKind.openai;

/// الإعداد الجاهز: هل هذا المزوّد بعينه يقرأ الصور؟
/// المزوّدون المعروفون معروفون مسبقًا، والرابط المخصص يتبع ما اختاره صاحبه،
/// لأن بعض خدمات صيغة OpenAI تقبل الصور وبعضها ترفضها — ولا نخمّن عنه.
bool configReadsImages(ProviderConfig cfg) =>
    providerReadsImages(cfg.kind) ||
    (cfg.kind == ProviderKind.custom && cfg.vision);

/// المزوّدين اللي بيقرو صوت مرفق.
bool providerReadsAudio(ProviderKind k) => k == ProviderKind.gemini;

/// الطلب اللي بيبعت رسالة لقسم واحد عند مزوّد معيّن.
ApiRequest buildChatRequest(ProviderConfig cfg, String system, String user,
    {List<MediaPart> media = const []}) {
  final base = cfg.baseOrDefault;
  final model = cfg.modelOrDefault;
  final key = cfg.apiKey.trim();

  switch (cfg.kind) {
    case ProviderKind.anthropic:
      return ApiRequest(
        '$base/messages',
        {
          'content-type': 'application/json',
          'x-api-key': key,
          'anthropic-version': '2023-06-01',
        },
        jsonEncode({
          'model': model,
          'max_tokens': 3000,
          'system': system,
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': user},
                for (final m in media)
                  {
                    'type': 'image',
                    'source': {
                      'type': 'base64',
                      'media_type': m.mimeType,
                      'data': m.base64,
                    },
                  },
              ],
            },
          ],
        }),
      );
    case ProviderKind.gemini:
      return ApiRequest(
        '$base/models/$model:generateContent?key=${Uri.encodeQueryComponent(key)}',
        {'content-type': 'application/json'},
        jsonEncode({
          'system_instruction': {
            'parts': [
              {'text': system}
            ]
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': user},
                for (final m in media)
                  {
                    'inline_data': {
                      'mime_type': m.mimeType,
                      'data': m.base64,
                    }
                  },
              ]
            }
          ],
          'generationConfig': {'temperature': 0.7, 'maxOutputTokens': 3000},
        }),
      );
    case ProviderKind.openai:
    case ProviderKind.deepseek:
    case ProviderKind.custom:
      return ApiRequest(
        '$base/chat/completions',
        {
          'content-type': 'application/json',
          'authorization': 'Bearer $key',
        },
        jsonEncode({
          'model': model,
          'temperature': 0.7,
          'messages': [
            {'role': 'system', 'content': system},
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': user},
                for (final m in media)
                  {
                    'type': 'image_url',
                    'image_url': {'url': 'data:${m.mimeType};base64,${m.base64}'},
                  },
              ],
            },
          ],
        }),
      );
  }
}

/// طلب قائمة الموديلات المتاحة على المفتاح.
ApiRequest buildModelsRequest(ProviderConfig cfg) {
  final base = cfg.baseOrDefault;
  final key = cfg.apiKey.trim();
  switch (cfg.kind) {
    case ProviderKind.anthropic:
      return ApiRequest('$base/models', {
        'x-api-key': key,
        'anthropic-version': '2023-06-01',
      }, '');
    case ProviderKind.gemini:
      return ApiRequest(
        '$base/models?key=${Uri.encodeQueryComponent(key)}',
        const {},
        '',
      );
    case ProviderKind.openai:
    case ProviderKind.deepseek:
    case ProviderKind.custom:
      return ApiRequest('$base/models', {
        'authorization': 'Bearer $key',
      }, '');
  }
}

/// النص الأصلي كما رجع من المزوّد، بلا تعديل.
String rawProviderError(int status, dynamic json, String body) {
  if (json is Map) {
    final err = json['error'];
    if (err is Map && err['message'] is String) {
      return 'HTTP $status — ${err['message']}';
    }
    if (err is String) return 'HTTP $status — $err';
    if (json['message'] is String) return 'HTTP $status — ${json['message']}';
  }
  final short = body.trim();
  return 'HTTP $status${short.isEmpty ? '' : ' — ${short.length > 400 ? short.substring(0, 400) : short}'}';
}

String parseChatResponse(ProviderKind kind, int status, String body) {
  dynamic json;
  try {
    json = jsonDecode(body);
  } catch (_) {
    json = null;
  }
  if (status < 200 || status >= 300) {
    throw ApiException(plainProviderError(status),
        raw: rawProviderError(status, json, body));
  }
  if (json is! Map) {
    throw ApiException(tr('رد غير مفهوم من المزوّد.'));
  }
  switch (kind) {
    case ProviderKind.anthropic:
      final parts = (json['content'] as List?) ?? const [];
      final text = parts
          .whereType<Map>()
          .map((m) => (m['text'] ?? '').toString())
          .join('\n')
          .trim();
      if (text.isEmpty) throw ApiException(tr('أعاد المزوّد ردًّا فارغًا.'));
      return text;
    case ProviderKind.gemini:
      final cands = (json['candidates'] as List?) ?? const [];
      if (cands.isEmpty) {
        throw ApiException(tr('أعاد المزوّد ردًّا فارغًا (قد يكون حظرًا أو حدًّا للاستخدام).'));
      }
      final content = (cands.first as Map)['content'];
      final parts = (content is Map ? content['parts'] : null) as List? ?? const [];
      final text = parts
          .whereType<Map>()
          .map((m) => (m['text'] ?? '').toString())
          .join('\n')
          .trim();
      if (text.isEmpty) throw ApiException(tr('أعاد المزوّد ردًّا فارغًا.'));
      return text;
    case ProviderKind.openai:
    case ProviderKind.deepseek:
    case ProviderKind.custom:
      final choices = (json['choices'] as List?) ?? const [];
      if (choices.isEmpty) throw ApiException(tr('أعاد المزوّد ردًّا فارغًا.'));
      final msg = (choices.first as Map)['message'];
      final text = (msg is Map ? (msg['content'] ?? '') : '').toString().trim();
      if (text.isEmpty) throw ApiException(tr('أعاد المزوّد ردًّا فارغًا.'));
      return text;
  }
}

List<String> parseModels(ProviderKind kind, int status, String body) {
  dynamic json;
  try {
    json = jsonDecode(body);
  } catch (_) {
    json = null;
  }
  if (status < 200 || status >= 300) {
    throw ApiException(plainProviderError(status),
        raw: rawProviderError(status, json, body));
  }
  if (json is! Map) throw ApiException(tr('رد غير مفهوم من المزوّد.'));
  final List<String> out = [];
  if (kind == ProviderKind.gemini) {
    for (final m in (json['models'] as List? ?? const [])) {
      if (m is Map && m['name'] is String) {
        final name = (m['name'] as String).replaceFirst('models/', '');
        final methods = m['supportedGenerationMethods'];
        final canGenerate = methods is List
            ? methods.contains('generateContent')
            : true;
        if (canGenerate) out.add(name);
      }
    }
  } else {
    for (final m in (json['data'] as List? ?? const [])) {
      if (m is Map && m['id'] is String) out.add(m['id'] as String);
    }
  }
  if (out.isEmpty) throw ApiException(tr('عمل المفتاح، لكن لم تُسترجع أي موديلات.'));
  out.sort();
  return out;
}

Future<List<String>> fetchModels(Transport t, ProviderConfig cfg) async {
  if (!cfg.hasKey) throw ApiException(tr('لا يوجد مفتاح.'));
  if (cfg.baseOrDefault.isEmpty) throw ApiException(tr('لا يوجد عنوان للخدمة.'));
  final req = buildModelsRequest(cfg);
  final res = await t.get(req.url, req.headers);
  return parseModels(cfg.kind, res.status, res.body);
}


/// هل انقطع رد المزوّد في منتصفه؟ لا نعتمد على حقل finish_reason لأنه غير
/// موجود عند كل المزوّدين، فنفحص البنية: بلوك كود غير مغلق، أو أقواس غير
/// متوازنة داخل الكود. الرد المقطوع لا يُخزَّن كأنه كامل.
bool looksTruncated(String text) {
  final fences = RegExp(r'```').allMatches(text).length;
  if (fences.isOdd) return true;
  for (final block in _codeBlocks(text)) {
    var depth = 0;
    for (final ch in block.split('')) {
      if (ch == '{') depth++;
      if (ch == '}') depth--;
      if (depth < 0) return true;
    }
    if (depth != 0) return true;
  }
  return false;
}

Iterable<String> _codeBlocks(String text) sync* {
  final re = RegExp(r'```[a-zA-Z]*\n(.*?)```', dotAll: true);
  for (final m in re.allMatches(text)) {
    yield m.group(1) ?? '';
  }
}

/// رد المزوّد مع عدد المرات التي احتاجها ليكتمل.
class Completion {
  final String text;
  final int passes;
  final bool complete;
  const Completion(this.text, this.passes, this.complete);
}

/// يكمل الرد إذا انقطع: يطلب من المزوّد أن يتابع من حيث توقف بالضبط، ويلصق
/// الباقي. إن لم يكتمل بعد [maxPasses] يرجّع complete=false ليفشل القسم
/// برسالة واضحة بدل أن يُخزَّن ملف ناقص كأنه كامل.
Future<Completion> completeLong(
  Transport t,
  ProviderConfig cfg,
  String system,
  String user, {
  List<MediaPart> media = const [],
  int maxPasses = 3,
}) async {
  var text = await complete(t, cfg, system, user, media: media);
  var passes = 1;
  while (passes < maxPasses && looksTruncated(text)) {
    final tail = text.length > 4000 ? text.substring(text.length - 4000) : text;
    final more = await complete(
      t,
      cfg,
      system,
      // l10n:content — مطالبة مزوّد، ليست نص واجهة.
      'أكمل ردك من حيث انقطع تمامًا. لا تعد كتابة ما سبق ولا تشرح، وابدأ من '
          'أول محرف ناقص. أغلق أي بلوك كود فتحته.\n\nآخر ما كتبته:\n$tail',
      media: media,
    );
    if (more.trim().isEmpty) break;
    text = '$text\n$more';
    passes++;
  }
  return Completion(text, passes, !looksTruncated(text));
}

Future<String> complete(
    Transport t, ProviderConfig cfg, String system, String user,
    {List<MediaPart> media = const []}) async {
  final req = buildChatRequest(cfg, system, user, media: media);
  final res = await t.post(req.url, req.headers, req.body);
  return parseChatResponse(cfg.kind, res.status, res.body);
}
