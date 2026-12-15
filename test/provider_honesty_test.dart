// صدق اسم المزوّد وشارة القسم: لا مزوّد بلا مفتاح، ولا اسم خدمة لم يضبطها صاحبه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:game_studio/l10n.dart';
import 'package:game_studio/main.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/store.dart';
import 'package:game_studio/ui/home_page.dart';

Future<AppState> _stateWith(StudioSettings settings) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(StudioStore());
  await state.load();
  await state.markOnboarded();
  await state.saveSettings(settings);
  return state;
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1080, 7200);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    state: state,
    child: const MaterialApp(home: HomePage()),
  ));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() => appLanguage = 'ar');

  testWidgets('بلا أي إعداد: لا اسم مزوّد ولا شارة «يعمل»', (tester) async {
    final state = await _stateWith(StudioSettings.defaults());
    await _pump(tester, state);

    expect(find.text('بلا مزوّد · نسخة تجريبية'), findsNWidgets(5));
    expect(find.text('يحتاج مفتاحًا'), findsNWidgets(5));
    expect(find.text('يعمل'), findsNothing);
    expect(find.textContaining('Manus'), findsNothing);
    expect(find.textContaining('رابط مخصص'), findsNothing);
  });

  testWidgets('مخصص بلا اسم ولا مفتاح: لا يُسمّى مزوّدًا', (tester) async {
    final settings = StudioSettings.defaults()
        .assignCustom('design', 'old-card')
        .withCustom(const CustomProvider(
          id: 'old-card',
          name: '',
          baseUrl: 'https://api.example.com/v1',
          model: 'some-model',
          apiKey: '',
        ));
    final state = await _stateWith(settings);
    await _pump(tester, state);

    expect(find.text('بلا مزوّد · نسخة تجريبية'), findsNWidgets(5));
    expect(find.text('يحتاج مفتاحًا'), findsNWidgets(5));
    expect(find.textContaining('Manus'), findsNothing);
  });

  testWidgets('مخصص مضبوط باسم ومفتاح: يظهر باسمه هو', (tester) async {
    final settings = StudioSettings.defaults()
        .assignCustom('design', 'cere')
        .withCustom(const CustomProvider(
          id: 'cere',
          name: 'Cerebras',
          baseUrl: 'https://api.cerebras.ai/v1',
          model: 'gpt-oss-120b',
          apiKey: 'csk-test',
        ));
    final state = await _stateWith(settings);
    await _pump(tester, state);

    expect(find.text('المزوّد: Cerebras'), findsOneWidget);
    expect(find.text('بلا مزوّد · نسخة تجريبية'), findsNWidgets(4));
    expect(find.textContaining('Manus'), findsNothing);
  });

  test('سبب النسخة التجريبية يقول الجزء الناقص', () {
    final missingModel = StudioSettings.defaults()
        .assignCustom('design', 'c1')
        .withCustom(const CustomProvider(
          id: 'c1',
          name: 'Cerebras',
          baseUrl: 'https://api.cerebras.ai/v1',
          model: '',
          apiKey: 'csk-test',
        ));
    expect(missingModel.demoReasonFor('design'), 'model');
    expect(demoReasonText('model'), 'بلا موديل');

    final missingKey = StudioSettings.defaults()
        .assignCustom('code', 'c2')
        .withCustom(const CustomProvider(
          id: 'c2',
          name: 'Groq',
          baseUrl: 'https://api.groq.com/openai/v1',
          model: 'openai/gpt-oss-120b',
          apiKey: '',
        ));
    expect(missingKey.demoReasonFor('code'), 'key');
    expect(demoReasonText('key'), 'بلا مفتاح');

    final deleted = StudioSettings.defaults().assignCustom('art', 'gone');
    expect(deleted.demoReasonFor('art'), 'deleted');
    expect(demoReasonText('deleted'), 'المزوّد المخصص محذوف');

    final ready = StudioSettings.defaults()
        .assignCustom('audio', 'c3')
        .withCustom(const CustomProvider(
          id: 'c3',
          name: 'Groq',
          baseUrl: 'https://api.groq.com/openai/v1',
          model: 'openai/gpt-oss-120b',
          apiKey: 'gsk-test',
        ));
    expect(ready.demoReasonFor('audio'), '');
    expect(ready.providerFor('audio').usable, isTrue);
  });
}
