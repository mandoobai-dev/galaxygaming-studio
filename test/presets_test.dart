// Cerebras كمزوّد ثانٍ: يضاف بضغطة، يُوجّه لقسم البرمجة، وطلبه يذهب لعنوانه.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

void main() {
  test('Cerebras مزوّد جاهز: عنوانه وموديله وسياقه كما في وثائقه', () {
    final c = endpointPresets.firstWhere((p) => p.name == 'Cerebras');
    expect(c.baseUrl, 'https://api.cerebras.ai/v1');
    expect(c.model, 'gpt-oss-120b');
    expect(c.note, contains('٦٥'));
    expect(c.vision, isFalse, reason: 'موديلات نصية — لا نَدّعي أنها ترى الصور');
  });

  test('Groq يبقى موجودًا كأول مزوّد مجاني', () {
    final g = endpointPresets.firstWhere((p) => p.name == 'Groq');
    expect(g.baseUrl, 'https://api.groq.com/openai/v1');
  });

  test('إضافته وتوجيهه لقسم البرمجة: القسم يكلّم Cerebras لا الافتراضي', () {
    final preset = endpointPresets.firstWhere((p) => p.name == 'Cerebras');
    final custom = CustomProvider(
      id: 'cere',
      name: preset.name,
      baseUrl: preset.baseUrl,
      model: preset.model,
      apiKey: 'csk-test',
    );
    var s = StudioSettings.defaults().withCustom(custom);
    s = s.assignCustom('code', 'cere');
    final cfg = s.providerFor('code');
    expect(cfg.kind, ProviderKind.custom);
    expect(cfg.baseOrDefault, 'https://api.cerebras.ai/v1');
    expect(cfg.modelOrDefault, 'gpt-oss-120b');
    expect(cfg.ready, isTrue);
    expect(cfg.displayName, 'Cerebras');
    // بقية الأقسام ما تغيّرت
    expect(s.providerFor('design').kind, ProviderKind.openai);
    expect(s.providerFor('quality').kind, ProviderKind.custom);
  });

  test('طلب Cerebras يذهب لعنوانه بصيغة OpenAI نفسها', () {
    const cfg = ProviderConfig(
      kind: ProviderKind.custom,
      apiKey: 'csk-test',
      model: 'gpt-oss-120b',
      baseUrl: 'https://api.cerebras.ai/v1',
      label: 'Cerebras',
    );
    final req = buildChatRequest(cfg, 'sys', 'user');
    expect(req.url, 'https://api.cerebras.ai/v1/chat/completions');
    expect(req.headers['authorization'], 'Bearer csk-test');
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    expect(body['model'], 'gpt-oss-120b');
  });

  test('الإعدادات تحفظ المزوّدين وتوجيههم بعد إعادة التحميل', () {
    final custom = CustomProvider(
      id: 'cere',
      name: 'Cerebras',
      baseUrl: 'https://api.cerebras.ai/v1',
      model: 'gpt-oss-120b',
      apiKey: 'csk-test',
    );
    final s = StudioSettings.defaults()
        .withCustom(custom)
        .assignCustom('code', 'cere');
    final back = StudioSettings.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect(back.customs.length, 1);
    expect(back.customs.first.name, 'Cerebras');
    expect(back.customAssignment['code'], 'cere');
    expect(back.providerFor('code').baseOrDefault,
        'https://api.cerebras.ai/v1');
  });
}
