import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/model.dart';

void main() {
  test('مفاتيح Cloudflare وZ.AI ونماذج الأقسام تعيش دورة حفظ كاملة', () {
    final s = StudioSettings.defaults().copyWith(
      cfToken: 'cf-secret',
      cfAccount: 'acc-123',
      zaiKey: 'zai-secret',
      deptModel: {'code': 'openai/gpt-oss-120b'},
    );
    final raw = jsonEncode(s.toJson());
    final back = StudioSettings.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map));
    expect(back.cfToken, 'cf-secret');
    expect(back.cfAccount, 'acc-123');
    expect(back.zaiKey, 'zai-secret');
    expect(back.deptModel['code'], 'openai/gpt-oss-120b');
  });
}
