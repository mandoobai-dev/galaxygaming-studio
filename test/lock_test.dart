import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_studio/lock.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('الرمز أربعة أرقام فقط', () {
    expect(isValidPin('1234'), isTrue);
    expect(isValidPin('123'), isFalse);
    expect(isValidPin('12345'), isFalse);
    expect(isValidPin('12a4'), isFalse);
    expect(isValidPin(''), isFalse);
  });

  test('الرمز لا يُخزَّن كما هو', () async {
    final store = LockStore();
    await store.setPin('4321');
    final sp = await SharedPreferences.getInstance();
    final all = sp.getKeys().map((k) => sp.get(k).toString()).join('|');
    expect(all.contains('4321'), isFalse);
    expect(await store.isEnabled(), isTrue);
  });

  test('التحقق يقبل الصحيح ويرفض الخطأ', () async {
    final store = LockStore();
    await store.setPin('1111');
    expect(await store.verifyPin('1111'), isTrue);
    expect(await store.verifyPin('1112'), isFalse);
    expect(await store.verifyPin(''), isFalse);
  });

  test('ملح مختلف لنفس الرمز يعطي بصمة مختلفة', () {
    expect(hashPin('1234', 'aaa'), isNot(hashPin('1234', 'bbb')));
    expect(hashPin('1234', 'aaa'), hashPin('1234', 'aaa'));
  });

  test('إطفاء القفل يمسح الرمز ولا يتركه صالحًا', () async {
    final store = LockStore();
    await store.setPin('2468', biometric: true);
    await store.disable();
    expect(await store.isEnabled(), isFalse);
    expect(await store.biometricEnabled(), isFalse);
    expect(await store.verifyPin('2468'), isFalse);
  });

  test('قفل بلا رمز محفوظ لا يفتح بأي رمز', () async {
    final store = LockStore();
    expect(await store.isEnabled(), isFalse);
    expect(await store.verifyPin('0000'), isFalse);
  });
}
