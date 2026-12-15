// سقف المخرجات: نطلب سقف الموديل المعلن صراحةً، فلا يُقطع الرد على سقف مجهول.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

ProviderConfig _cfg(String model) => ProviderConfig(
      kind: ProviderKind.custom,
      apiKey: 'k',
      baseUrl: 'https://api.groq.com/openai/v1',
      model: model,
    );

void main() {
  test('موديل gpt-oss يطلب سقفه المعلن', () {
    final req = buildChatRequest(_cfg('openai/gpt-oss-120b'), 's', 'u');
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    expect(body['max_tokens'], 65536);
  });

  test('موديل غير معروف: سقف آمن يقبله المزوّد', () {
    final req = buildChatRequest(_cfg('some-model'), 's', 'u');
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    expect(body['max_tokens'], 8192);
  });

  test('كل عائلة لها سقفها', () {
    expect(providerMaxOutput(_cfg('gpt-4o-mini')), 16384);
    expect(providerMaxOutput(_cfg('claude-sonnet-4-5')), 8192);
    expect(providerMaxOutput(_cfg('gemini-2.5-flash')), 8192);
    expect(providerMaxOutput(_cfg('deepseek-chat')), 8192);
  });
}
