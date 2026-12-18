import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'model.dart';
import 'l10n.dart';
import 'security.dart';

class HttpResult {
  final int status;
  final String body;
  final String location;

  /// هيدرز الرد بأحرف صغيرة — منها retry-after اللي بيحدد مدة الانتظار.
  final Map<String, String> headers;
  const HttpResult(this.status, this.body,
      {this.location = '', this.headers = const {}});
}

/// أي شيء بيوصل الشبكة. الاختبارات بتحط نسخة وهمية مكانه.
abstract class Transport {
  Future<HttpResult> post(String url, Map<String, String> headers, String body);
  Future<HttpResult> get(String url, Map<String, String> headers);
  Future<HttpResult> patch(String url, Map<String, String> headers, String body);

  /// PUT — تستخدمه Contents API عند أول كتابة في مستودع فارغ.
  Future<HttpResult> put(String url, Map<String, String> headers, String body);

  /// طلب واحد بلا متابعة تحويلات — لازم من أجل روابط GitHub الموقّعة،
  /// اللي بترفض الهيدرز لو انبعتت مع التحويل.
  Future<HttpResult> getOnce(String url, Map<String, String> headers);
}

class IoTransport implements Transport {
  /// مهلة الطلب كله (اتصال + إرسال + قراءة)، لا لكل مرحلة وحدها:
  /// عند انتهائها يُغلق العميل قسرًا فيُقطع الاتصال فعلًا، ولا يبقى
  /// طلب زومبي يستهلك الحصة بعد أن انتقلنا لاحتياطي.
  final Duration timeout;
  IoTransport({this.timeout = const Duration(seconds: 120)});

  IoTransport withTimeout(Duration t) =>
      t < timeout ? IoTransport(timeout: t) : this;

  Future<T> _within<T>(DateTime deadline, Future<T> Function() run) {
    final left = deadline.difference(DateTime.now());
    if (left <= Duration.zero) {
      throw TimeoutException('request deadline exceeded');
    }
    return run().timeout(left);
  }

  HttpClient _open() =>
      HttpClient()..connectionTimeout = const Duration(seconds: 25);

  /// هيدرز الرد كخريطة بأحرف صغيرة — نحتاج retry-after عند 429.
  static Map<String, String> _headers(HttpClientResponse res) {
    final out = <String, String>{};
    res.headers.forEach((name, values) {
      out[name.toLowerCase()] = values.join(', ');
    });
    return out;
  }

  /// حارس النقل: لا نرسل مفتاحًا أو محادثة على http غير مشفّر.
  void _requireSecure(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw ApiException(
          tr('يجب أن يكون الاتصال https. العنوان الحالي: ${uri?.scheme ?? '?'}:// — ' 'ولا يُرسل المفتاح على اتصال غير مشفّر.'));
    }
  }

  Future<HttpResult> _send(
    String method,
    String url,
    Map<String, String> headers, {
    String? body,
    bool followRedirects = true,
  }) async {
    _requireSecure(url);
    final deadline = DateTime.now().add(timeout);
    final client = _open();
    try {
      final uri = Uri.parse(url);
      final req = await _within(
          deadline,
          () => switch (method) {
                'POST' => client.postUrl(uri),
                'PATCH' => client.patchUrl(uri),
                'PUT' => client.putUrl(uri),
                _ => client.getUrl(uri),
              });
      req.followRedirects = followRedirects;
      headers.forEach((k, v) => req.headers.set(k, v));
      if (body != null) {
        final bytes = utf8.encode(body);
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await _within(deadline, () => req.close());
      final text =
          await _within(deadline, () => res.transform(utf8.decoder).join());
      return HttpResult(res.statusCode, text,
          location: res.headers.value('location') ?? '',
          headers: _headers(res));
    } finally {
      // إغلاق قسري: عند انتهاء المهلة يُقطع المقبس، لا يُترك الطلب
      // يكمل في الخلفية ويستهلك حصة المزوّد.
      client.close(force: true);
    }
  }

  @override
  Future<HttpResult> post(String url, Map<String, String> headers, String body) =>
      _send('POST', url, headers, body: body);

  @override
  Future<HttpResult> getOnce(String url, Map<String, String> headers) =>
      _send('GET', url, headers, followRedirects: false);

  @override
  Future<HttpResult> patch(
          String url, Map<String, String> headers, String body) =>
      _send('PATCH', url, headers, body: body);

  @override
  Future<HttpResult> put(String url, Map<String, String> headers, String body) =>
      _send('PUT', url, headers, body: body);

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) =>
      _send('GET', url, headers);
}

class ApiRequest {
  final String url;
  final Map<String, String> headers;
  final String body;
  const ApiRequest(this.url, this.headers, this.body);
}

/// حدود السرعة كما أعلنها المزوّد نفسه في هيدرز الرد — لا كما يخمّنها التطبيق.
/// المزوّد هو المرجع الوحيد لِما بقي؛ إن لم يعلن شيئًا فالكم غير معروف.
class RateLimit {
  final int? remainingRequests;
  final int? remainingTokens;
  final String? resetRequests;
  final String? resetTokens;
  const RateLimit({
    this.remainingRequests,
    this.remainingTokens,
    this.resetRequests,
    this.resetTokens,
  });

  bool get known => remainingRequests != null || remainingTokens != null;

  /// يقرأ x-ratelimit-remaining-requests / -tokens. لا يخترع رقمًا.
  static RateLimit? fromHeaders(Map<String, String> h) {
    int? num(String key) {
      final v = h[key];
      if (v == null) return null;
      final t = v.trim();
      if (t.isEmpty) return null;
      return int.tryParse(t);
    }

    final rr = num('x-ratelimit-remaining-requests');
    final rt = num('x-ratelimit-remaining-tokens');
    if (rr == null && rt == null) return null;
    return RateLimit(
      remainingRequests: rr,
      remainingTokens: rt,
      resetRequests: h['x-ratelimit-reset-requests'],
      resetTokens: h['x-ratelimit-reset-tokens'],
    );
  }
}

/// من يسمع حدود المزوّد حين يعلنها. يُضبط من التطبيق مرة واحدة.
void Function(ProviderKind kind, RateLimit limit)? rateLimitSink;

/// يُنادى قبل كل طلب فعلي يخرج لمزوّد (محاولة أولى، إعادة 429،
/// استكمال مقطوع) — العدّ على المحاولات لا على الأقسام.
void Function(ProviderKind kind)? callSink;

/// كم طلبًا خرج اليوم لهذا النوع — لفرض سقف اليوم قبل الإرسال.
int Function(ProviderKind kind)? usageToday;

/// إلغاء تعاوني: عند إلغائه لا تبدأ محاولة جديدة ولا استكمال،
/// والطلب الجاري تُقطع مهلته الكلية في النقل نفسه.
class CancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// بلغ سقف اليوم الذي حدّده المستخدم لهذا المزوّد — لم يُرسل الطلب.
class DailyCapReached extends ApiException {
  final int cap;
  DailyCapReached(this.cap)
      : super(tr(
            'بلغت سقف اليوم الذي حدّدته لهذا المزوّد ($cap طلبًا)، فلم يُرسل طلب جديد. ارفع السقف من «المفاتيح» أو انتظر إلى الغد.'));
}

/// رسالة عربية واضحة من كود الحالة — ويُحفظ الكود والنص الأصلي تحتها.
String plainProviderError(int status) {
  if (status == 401 || status == 403) {
    return tr('المفتاح غير صحيح، أو لا يملك صلاحية على هذا الموديل.');
  }
  if (status == 402) return tr('المزوّد يطلب رصيدًا — انتهى الرصيد أو رُفضت البطاقة.');
  if (status == 404) return tr('الموديل أو العنوان غير موجود. راجع اسم الموديل.');
  if (status == 410) {
    return tr('المزوّد سحب هذا الموديل (410) — لم يبقَ متاحًا، فلا فائدة من إعادة المحاولة. اختر موديلًا آخر.');
  }
  if (status == 413) return tr('الطلب أكبر من المسموح. أزل ملفًا أو اختصر التوجيه.');
  if (status == 429) {
    return tr('انتهى رصيدك اليومي عند هذا المزوّد، أو أنه يحدّ من عدد الطلبات. أعد المحاولة بعد قليل أو غيّر المزوّد.');
  }
  if (status >= 500) return tr('خدمة المزوّد متوقفة الآن. أعد المحاولة بعد دقائق.');
  return tr('لم ينجح الطلب عند المزوّد.');
}

/// رمز HTTP من خطأ مزوّد، من نصه الخام («HTTP 500 — ...») لا من أي رقم
/// عابر في الرسالة. null إن لم يحمل الخطأ رمزاً.
int? providerHttpStatus(Object e) {
  final raw = e is ApiException ? e.raw : '';
  final m = RegExp(r'HTTP\s+(\d{3})\b').firstMatch('$raw ${e.toString()}');
  return m == null ? null : int.parse(m.group(1)!);
}

/// هل الرفض يعني «هذا المزوّد لا يستطيع خدمة هذا الطلب» لا «انقطاع مؤقت»؟
/// 410 موديل مسحوب، و5028/5035 عند Cloudflare تعني موديلًا متقاعدًا أو محجوبًا
/// على الحساب. هذه لا تُعاد، بل يُنتقل إلى المزوّد التالي مباشرة.
/// المطابقة لرمز كامل: «1410 رمز» ليست 410.
bool providerCannotServe(Object e) {
  if (providerHttpStatus(e) == 410) return true;
  final raw = e is ApiException ? e.raw : '';
  final all = '$raw ${e.toString()}';
  return RegExp(r'\b5028\b').hasMatch(all) ||
      RegExp(r'\b5035\b').hasMatch(all);
}

/// هل فشل المزوّد فشلاً يستحق تجربة الاحتياطي: خدمته متوقفة (5xx)، أو
/// مفتاحه مرفوض عنده (401)، أو موديله غير موجود عنده (404) — فمزود آخر
/// بمفتاحه وموديله قد يخدم القسم بدل توقفه كله على خطأ إعداد واحد.
/// إيقاف الاحتياطي الذي اختاره المستخدم يبقى حاكماً فوق هذا كله.
bool providerFailedForFallback(Object e) {
  final status = providerHttpStatus(e);
  if (status == null) return false;
  return status == 401 || status == 404 || status >= 500;
}

/// المزوّد مشغول الآن: 429، أو طلب انتظار أطول مما نقبله. ليست عطلًا،
/// وليست حصة خلصت — مجرّد «جرّب مزوّدًا آخر الآن».
class ProviderBusy extends ApiException {
  /// ما طلبه المزوّد من انتظار، إن ذكره.
  final Duration? asked;
  ProviderBusy(super.message, {super.raw, this.asked});
}

/// انتهت مهلة المزوّد دون رد — ليست رفضًا ولا خطأ إعداد، بل «لا يخدمنا
/// الآن»: تُعامل كالمشغول، فينتقل القسم إلى المزوّد الاحتياطي التالي بدل
/// أن يتوقف المشروع كله على TimeoutException خام لا يفهمه المستخدم.
class ProviderTimeout extends ApiException {
  /// المهلة التي انتهت.
  final Duration limit;
  ProviderTimeout(this.limit, {super.raw})
      : super(tr(
            'انتهت مهلة المزوّد بعد ${(limit.inMilliseconds / 1000).ceil()} ثانية دون رد — قد يكون مضغوطًا الآن.'));
}

/// هل هذا الفشل انتهاء مهلة؟ من نقلنا (ProviderTimeout) أو من أي طبقة
/// تحتنا رمت TimeoutException خامًا قبل أن نحوّلها.
bool isProviderTimeout(Object e) {
  if (e is ProviderTimeout || e is TimeoutException) return true;
  final m = e.toString().toLowerCase();
  return m.contains('timeoutexception') || m.contains('timed out');
}

class ApiException implements Exception {
  final String message;
  ApiException(String message, {String raw = ''})
      : message = redactSecrets(message),
        raw = redactSecrets(raw);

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

/// الوسائط التي يقرأها هذا المزوّد بعينه: الاحتياطي الذي لا يقرأ
/// الصور لا تصله صور المستخدم أصلًا، لا تُرسل ثم تُرفض أو تُهمل.
List<MediaPart> mediaForConfig(ProviderConfig cfg, List<MediaPart> media) => [
      for (final m in media)
        if ((m.mimeType.startsWith('image/') && configReadsImages(cfg)) ||
            (m.mimeType.startsWith('audio/') && providerReadsAudio(cfg.kind)))
          m,
    ];

/// سقف المخرجات المعلن للموديل، وإلا سقف آمن يقبله معظم المزوّدين.
/// الرقم من وثائق المزوّد (Groq: gpt-oss-120b حدّه ٦٥٥٣٦ رمز مخرج).
int providerMaxOutput(ProviderConfig cfg) {
  final m = cfg.modelOrDefault.toLowerCase();
  if (m.contains('gpt-oss')) return 65536;
  if (m.contains('gpt-4o') || m.contains('gpt-4.1')) return 16384;
  if (m.contains('claude')) return 8192;
  if (m.contains('gemini')) return 8192;
  if (m.contains('deepseek')) return 8192;
  return 8192;
}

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
          'max_tokens': providerMaxOutput(cfg),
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
      // المفتاح في ترويسة x-goog-api-key، لا في رابط الطلب: الروابط
      // تُسجَّل وتُنسخ، والترويسة لا تظهر في أيٍّ منهما.
      return ApiRequest(
        '$base/models/$model:generateContent',
        {'content-type': 'application/json', 'x-goog-api-key': key},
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
          'generationConfig': {
            'temperature': 0.7,
            'maxOutputTokens': providerMaxOutput(cfg)
          },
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
          // نطلب السقف المعلن للموديل صراحةً، فلا يُقطع الرد على سقف افتراضي
          // صغير لا نعرفه. والاستكمال أدناه يغطّي ما بقي.
          'max_tokens': providerMaxOutput(cfg),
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
        '$base/models',
        {'x-goog-api-key': key},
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
    throw ApiException(tr('ردٌّ غير مفهوم من المزوّد.'));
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
  if (json is! Map) throw ApiException(tr('ردٌّ غير مفهوم من المزوّد.'));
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

  /// اسم المزوّد الاحتياطي الذي أنقذ الطلب — فارغ إذا أجاب مزوّدك المضبوط.
  final String servedBy;

  const Completion(this.text, this.passes, this.complete,
      {this.servedBy = ''});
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
  int maxPasses = 4,
  bool arabicContinue = true,
  RetryPolicy policy = RetryPolicy.standard,
  Future<void> Function(Duration)? wait,
  CancelToken? cancel,
  DateTime? deadline,
}) async {
  var text = await complete(t, cfg, system, user,
      media: media, policy: policy, wait: wait, cancel: cancel, deadline: deadline);
  var passes = 1;
  while (passes < maxPasses && looksTruncated(text)) {
    // لا استكمال بعد الإلغاء أو نفاد الميزانية: طلب جديد بعد المهلة
    // يستهلك الحصة بالتوازي مع الاحتياطي الذي انتقلنا إليه.
    if (cancel?.isCancelled == true ||
        (deadline != null && !DateTime.now().isBefore(deadline))) {
      throw ProviderTimeout(policy.attemptTimeout);
    }
    final tail = text.length > 4000 ? text.substring(text.length - 4000) : text;
    final more = await complete(
      t,
      cfg,
      system,
      // l10n:content — مطالبة مزوّد، ليست نص واجهة.
      arabicContinue
          // l10n:content — مطالبة مزوّد، ليست نص واجهة.
          ? 'أكمل ردك من حيث انقطع تمامًا. لا تعد كتابة ما سبق ولا تشرح، وابدأ من '
              'أول محرف ناقص. أغلق أي بلوك كود فتحته.\n\nآخر ما كتبته:\n$tail'
          : 'Continue your reply exactly where it stopped. Do not rewrite what '
              'you already wrote and do not explain; start at the first missing '
              'character and close any code block you left open.\n\nThe end of '
              'what you wrote:\n$tail',
      media: media,
      policy: policy,
      wait: wait,
      cancel: cancel,
      deadline: deadline,
    );
    if (more.trim().isEmpty) break;
    text = '$text\n$more';
    passes++;
  }
  return Completion(text, passes, !looksTruncated(text));
}

/// سياسة الانتظار عند حدّ السرعة (HTTP 429): المزوّد بيقول كم ثانية ينتظر،
/// فننتظر ونعيد نفس الطلب — بدل ما نعيد القسم أو الجولة من أولها.
class RetryPolicy {
  /// عدد المحاولات الكلي — أول طلب محسوب منها.
  final int attempts;

  /// أطول انتظار واحد نقبله. أطول من ذلك نفشل بسرعة برسالة تقول المدة.
  final Duration maxWait;

  /// الانتظار لما المزوّد ما يحدد مدة.
  final Duration fallbackWait;

  /// هامش فوق مدة المزوّد — الحدود بالثانية، والطلب بيرجع قبلها بلحظة.
  final Duration grace;

  /// مهلة طلب واحد كاملًا (لا لكل مرحلة اتصال): إن لم يردّ المزوّد خلالها
  /// نعتبره مضغوطًا وننتقل للاحتياطي، بدل تعليق القسم دقيقتين لكل مرحلة.
  final Duration attemptTimeout;

  const RetryPolicy({
    this.attempts = 4,
    this.maxWait = const Duration(seconds: 120),
    this.fallbackWait = const Duration(seconds: 20),
    this.grace = const Duration(milliseconds: 500),
    this.attemptTimeout = const Duration(seconds: 90),
  });

  static const RetryPolicy standard = RetryPolicy();

  /// نفس السياسة بسقوف لا تتجاوز ما بقي من ميزانية القسم الكلية.
  RetryPolicy capped(Duration remaining) => RetryPolicy(
        attempts: attempts,
        maxWait: maxWait > remaining ? remaining : maxWait,
        fallbackWait: fallbackWait,
        grace: grace,
        attemptTimeout:
            attemptTimeout > remaining ? remaining : attemptTimeout,
      );
}

Future<void> _waitReal(Duration d) => Future<void>.delayed(d);

int _seconds(Duration d) => (d.inMilliseconds / 1000).ceil();

/// المدة اللي طلبها المزوّد قبل إعادة المحاولة: هيدر retry-after أولًا،
/// وبعده نص الرسالة (Groq بيكتب: try again in 32.0775s).
Duration? providerWait(HttpResult res) {
  final header = (res.headers['retry-after'] ?? '').trim();
  if (header.isNotEmpty) {
    final secs = double.tryParse(header);
    if (secs != null && secs >= 0) {
      return Duration(milliseconds: (secs * 1000).round());
    }
    try {
      final when = HttpDate.parse(header);
      final d = when.difference(DateTime.now());
      if (d > Duration.zero) return d;
    } catch (_) {
      // هيدر غير مفهوم — نكمل على نص الرسالة.
    }
  }
  final body = res.body;
  final mins = RegExp(r'in\s+(\d+)\s*m\s*([\d.]+)\s*s', caseSensitive: false)
      .firstMatch(body);
  if (mins != null) {
    return Duration(
        milliseconds: int.parse(mins.group(1)!) * 60000 +
            (double.parse(mins.group(2)!) * 1000).round());
  }
  final secs = RegExp(
          r'(?:try again|retry|wait)\s+(?:in|after)\s+([\d.]+)\s*(ms|s)\b',
          caseSensitive: false)
      .firstMatch(body);
  if (secs != null) {
    final v = double.parse(secs.group(1)!);
    return secs.group(2)!.toLowerCase() == 'ms'
        ? Duration(milliseconds: v.round())
        : Duration(milliseconds: (v * 1000).round());
  }
  return null;
}

/// نوع الـ429: حدّ مؤقت بالدقيقة، أو حصة/رصيد خلص، أو رفض ما بيقول نوعه.
enum RateLimitKind { temporary, exhausted, unknown }

/// علامات أن الرسالة تقول إن الحصة أو الرصيد انتهى — وهذا لا يُعاد.
/// «billing» وحدها ليست علامة: رسالة Groq عن حدّ الدقيقة بتحمل رابط billing.
final List<RegExp> _exhaustedMarks = [
  RegExp(r'insufficient[_ ]quota'),
  RegExp(r'insufficient[_ ]balance'),
  RegExp(r'exceeded your current quota'),
  RegExp(r'tokens per day'),
  RegExp(r'requests per day'),
  RegExp(r'\bper day\b'),
  RegExp(r'\btpd\b'),
  RegExp(r'\brpd\b'),
  RegExp(r'daily limit'),
  RegExp(r'daily quota'),
  RegExp(r'quota exceeded'),
  RegExp(r'out of credits'),
  RegExp(r'credit balance'),
  RegExp(r'no credit'),
];

/// علامات الحدّ المؤقت: نص عن الدقيقة، أو صيغة "أعد المحاولة بعد".
final List<RegExp> _temporaryMarks = [
  RegExp(r'tokens per minute'),
  RegExp(r'requests per minute'),
  RegExp(r'\bper minute\b'),
  RegExp(r'\btpm\b'),
  RegExp(r'\brpm\b'),
  RegExp(r'rate[_ ]limit'),
  RegExp(r'too many requests'),
  RegExp(r'try again'),
  RegExp(r'retry after'),
  RegExp(r'overloaded'),
];

/// 429 مؤقت ولا حصة خلصت؟ نقرأ رسالة المزوّد نفسها.
/// الحصة أو الرصيد تُفحص أولًا: رسالة الحصة اليومية بتحمل كلمة rate limit كمان.
RateLimitKind classify429(HttpResult res) {
  final body = res.body.toLowerCase();
  for (final re in _exhaustedMarks) {
    if (re.hasMatch(body)) return RateLimitKind.exhausted;
  }
  if (providerWait(res) != null) return RateLimitKind.temporary;
  for (final re in _temporaryMarks) {
    if (re.hasMatch(body)) return RateLimitKind.temporary;
  }
  return RateLimitKind.unknown;
}

/// رسالة الرفض اللي ما بينعاد: تقول الحقيقة اللي قالها المزوّد، بلا تحويل
/// حصة خلصت إلى «حدّ بالدقيقة» ولا العكس.
ApiException _notTemporary(HttpResult res, RateLimitKind kind) {
  dynamic json;
  try {
    json = jsonDecode(res.body);
  } catch (_) {
    json = null;
  }
  final raw = rawProviderError(res.status, json, res.body);
  if (kind == RateLimitKind.exhausted) {
    return ProviderBusy(
        tr('المزوّد رفض الطلب (429) ويقول إن الحصة أو الرصيد انتهى — إعادة المحاولة لا تفيد. راجع رصيدك عنده أو غيّر المزوّد.'),
        raw: raw);
  }
  return ProviderBusy(
      tr('المزوّد رفض الطلب (429) ولم يذكر أنه حدّ مؤقت، فلم تُعَد المحاولة. راجع حساب المزوّد أو أعد المحاولة بعد قليل.'),
      raw: raw);
}

/// رسالة دقيقة لما تنتهي محاولات 429: تقول إنه حدّ بالدقيقة، وكم انتظرنا،
/// وكم مرة أعدنا — بلا ادعاء أن الرصيد اليومي انتهى.
ApiException _rateLimited(HttpResult res, List<Duration> waits,
    {Duration? asked}) {
  dynamic json;
  try {
    json = jsonDecode(res.body);
  } catch (_) {
    json = null;
  }
  final raw = rawProviderError(res.status, json, res.body);
  if (asked != null) {
    return ProviderBusy(
        tr('المزوّد طلب الانتظار ${_seconds(asked)} ثانية قبل إعادة المحاولة — أطول من الحد الذي نقبله، فلا ننتظر.'),
        raw: raw,
        asked: asked);
  }
  if (waits.isEmpty) {
    return ProviderBusy(
        tr('المزوّد حدّ عدد الرموز بالدقيقة ورفض الطلب. أعد المحاولة بعد قليل.'),
        raw: raw);
  }
  final total = waits.fold(Duration.zero, (a, b) => a + b);
  return ProviderBusy(
      tr('المزوّد حدّ عدد الرموز بالدقيقة: انتظرنا ${_seconds(total)} ثانية وأعدنا نفس الطلب ${waits.length} مرة، وما زال يرفض. أعد المحاولة بعد دقيقة.'),
      raw: raw);
}

/// طلب واحد لقسم واحد. عند 429 ننتظر المدة اللي طلبها المزوّد ونعيد نفس
/// الطلب — القسم ما بينعاد، ولا الجولة، ولا ينضاع أي شغل ناجح قبله.
Future<String> complete(
    Transport t, ProviderConfig cfg, String system, String user,
    {List<MediaPart> media = const [],
    RetryPolicy policy = RetryPolicy.standard,
    Future<void> Function(Duration)? wait,
    CancelToken? cancel,
    DateTime? deadline}) async {
  final req = buildChatRequest(cfg, system, user,
      media: mediaForConfig(cfg, media));
  final waits = <Duration>[];
  for (var attempt = 1;; attempt++) {
    if (cancel?.isCancelled == true) {
      throw ProviderTimeout(policy.attemptTimeout);
    }
    var attemptTimeout = policy.attemptTimeout;
    if (deadline != null) {
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) throw ProviderTimeout(policy.attemptTimeout);
      if (left < attemptTimeout) attemptTimeout = left;
    }
    // سقف اليوم يُفرض قبل الإرسال، لا يُعرض فقط: بلغته = لا طلب يخرج.
    if (cfg.dailyCap > 0 &&
        usageToday != null &&
        usageToday!(cfg.kind) >= cfg.dailyCap) {
      throw DailyCapReached(cfg.dailyCap);
    }
    callSink?.call(cfg.kind);
    final HttpResult res;
    try {
      // مهلة الطلب كله، والنقل الحقيقي يُنسخ بها فيُقطع المقبس عندها
      // فعلًا؛ هامش ثانية ليلحق الإغلاق القسري قبل إعلان المهلة.
      final transport = t is IoTransport ? t.withTimeout(attemptTimeout) : t;
      res = await transport
          .post(req.url, req.headers, req.body)
          .timeout(attemptTimeout + const Duration(seconds: 1));
    } on TimeoutException catch (e) {
      throw ProviderTimeout(attemptTimeout, raw: '$e');
    }
    // المزوّد هو من يعرف كم بقي — نأخذ رقمه من هيدرز رده، نجاحًا كان أو رفضًا.
    final announced = RateLimit.fromHeaders(res.headers);
    if (announced != null) rateLimitSink?.call(cfg.kind, announced);
    if (res.status != 429) {
      return parseChatResponse(cfg.kind, res.status, res.body);
    }
    final kind = classify429(res);
    // الحصة أو الرصيد الخالص ما بينعاد: الانتظار ما بيزيده.
    if (kind != RateLimitKind.temporary) throw _notTemporary(res, kind);
    final asked = providerWait(res);
    if (attempt >= policy.attempts) throw _rateLimited(res, waits);
    final want = (asked ?? policy.fallbackWait) + policy.grace;
    // انتظار طويل (ساعات أو أيام) = المزوّد لا يخدمنا الآن: ننتقل بدل الانتظار.
    if (asked != null && asked.inSeconds >= 120) {
      throw _rateLimited(res, waits, asked: asked);
    }
    if (want > policy.maxWait) {
      throw _rateLimited(res, waits, asked: asked);
    }
    // انتظار يتجاوز الميزانية الباقية لا يبدأ: بعده محاولة زومبي.
    if (deadline != null &&
        DateTime.now().add(want).isAfter(deadline)) {
      throw _rateLimited(res, waits, asked: asked);
    }
    waits.add(want);
    await (wait ?? _waitReal)(want);
  }
}
