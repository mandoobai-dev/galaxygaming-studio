import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

void main() {
  group('بناء الطلبات', () {
    test('OpenAI: نقطة النهاية والهيدر والرسائل', () {
      final cfg = ProviderConfig(kind: ProviderKind.openai, apiKey: 'sk-1', model: 'm1');
      final r = buildChatRequest(cfg, 'نظام', 'سؤال');
      expect(r.url, 'https://api.openai.com/v1/chat/completions');
      expect(r.headers['authorization'], 'Bearer sk-1');
      final body = jsonDecode(r.body) as Map;
      expect(body['model'], 'm1');
      expect((body['messages'] as List).length, 2);
      expect(((body['messages'] as List)[0] as Map)['role'], 'system');
    });

    test('DeepSeek: نفس شكل OpenAI على عنوانه', () {
      final cfg = ProviderConfig(kind: ProviderKind.deepseek, apiKey: 'sk-2');
      final r = buildChatRequest(cfg, 's', 'u');
      expect(r.url, 'https://api.deepseek.com/v1/chat/completions');
      expect(r.headers['authorization'], 'Bearer sk-2');
    });

    test('Claude: /messages وهيدر x-api-key وإصدار', () {
      final cfg = ProviderConfig(kind: ProviderKind.anthropic, apiKey: 'sk-ant');
      final r = buildChatRequest(cfg, 'نظام', 'سؤال');
      expect(r.url, 'https://api.anthropic.com/v1/messages');
      expect(r.headers['x-api-key'], 'sk-ant');
      expect(r.headers['anthropic-version'], isNotEmpty);
      final body = jsonDecode(r.body) as Map;
      expect(body['system'], 'نظام');
      expect(body['max_tokens'], greaterThan(0));
    });

    test('Gemini: الموديل بالمسبار والمفتاح بالترويسة لا بالرابط', () {
      final cfg = ProviderConfig(kind: ProviderKind.gemini, apiKey: 'AIza-x', model: 'gemini-2.5-flash');
      final r = buildChatRequest(cfg, 'نظام', 'سؤال');
      expect(r.url, contains('models/gemini-2.5-flash:generateContent'));
      expect(r.url, isNot(contains('key=')));
      expect(r.headers['x-goog-api-key'], 'AIza-x');
      final body = jsonDecode(r.body) as Map;
      expect(body['system_instruction'], isNotNull);
      expect(body['contents'], isNotNull);
    });

    test('الرابط المخصص بيستخدم العنوان اللي كتبه', () {
      final cfg = ProviderConfig(
          kind: ProviderKind.custom, apiKey: 'k', model: 'mm', baseUrl: 'https://api.test/v1/');
      final r = buildChatRequest(cfg, 's', 'u');
      expect(r.url, 'https://api.test/v1/chat/completions');
    });
  });

  group('قراءة الردود', () {
    test('OpenAI', () {
      const body = '{"choices":[{"message":{"content":"مرحبا"}}]}';
      expect(parseChatResponse(ProviderKind.openai, 200, body), 'مرحبا');
    });

    test('Claude', () {
      const body = '{"content":[{"type":"text","text":"مرحبا"},{"type":"text","text":"ثاني"}]}';
      expect(parseChatResponse(ProviderKind.anthropic, 200, body), 'مرحبا\nثاني');
    });

    test('Gemini', () {
      const body = '{"candidates":[{"content":{"parts":[{"text":"مرحبا"}]}}]}';
      expect(parseChatResponse(ProviderKind.gemini, 200, body), 'مرحبا');
    });

    test('خطأ 401 بيوصل بالعربي، والنص الأصلي محفوظ تحته', () {
      const body = '{"error":{"message":"Incorrect API key"}}';
      expect(
        () => parseChatResponse(ProviderKind.openai, 401, body),
        throwsA(predicate((e) =>
            e is ApiException &&
            e.message.contains('المفتاح غير صحيح') &&
            e.raw.contains('Incorrect API key'))),
      );
    });

    test('429 يقول انتهى الرصيد اليومي، و500 يقول الخدمة متوقفة', () {
      expect(plainProviderError(429), contains('رصيدك اليومي'));
      expect(plainProviderError(500), contains('متوقفة'));
      expect(plainProviderError(404), contains('الموديل'));
    });

    test('رد فارغ بيرمي', () {
      expect(() => parseChatResponse(ProviderKind.openai, 200, '{"choices":[]}'),
          throwsA(isA<ApiException>()));
    });

    test('قائمة الموديلات من OpenAI', () {
      const body = '{"data":[{"id":"b"},{"id":"a"}]}';
      expect(parseModels(ProviderKind.openai, 200, body), ['a', 'b']);
    });

    test('قائمة موديلات Gemini بتنشال منها models/', () {
      const body = '{"models":[{"name":"models/gemini-2.5-flash","supportedGenerationMethods":["generateContent"]},{"name":"models/embedding-1","supportedGenerationMethods":["embedContent"]}]}';
      expect(parseModels(ProviderKind.gemini, 200, body), ['gemini-2.5-flash']);
    });
  });
}
