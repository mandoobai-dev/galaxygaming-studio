import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قفل محلي للتطبيق: رمز PIN من أربعة أرقام، وبصمة إن وُجدت.
///
/// لا حساب، ولا اسم مستخدم، ولا خادم، ولا كلمة مرور. كل شيء على الجهاز.
/// الرمز لا يُخزَّن كما هو: نخزّن بصمة SHA-256 مع ملح عشوائي.
class LockStore {
  static const _kEnabled = 'studio.lock.enabled';
  static const _kSalt = 'studio.lock.salt';
  static const _kHash = 'studio.lock.hash';
  static const _kBiometric = 'studio.lock.biometric';

  /// هل القفل مفعّل؟ لا يكون مفعّلًا إلا إذا كان هناك رمز محفوظ.
  Future<bool> isEnabled() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final on = sp.getBool(_kEnabled) ?? false;
      final hash = sp.getString(_kHash) ?? '';
      return on && hash.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> biometricEnabled() async {
    try {
      final sp = await SharedPreferences.getInstance();
      return (sp.getBool(_kBiometric) ?? false);
    } catch (_) {
      return false;
    }
  }

  /// يضبط رمزًا جديدًا ويشغّل القفل.
  Future<void> setPin(String pin, {bool biometric = false}) async {
    final sp = await SharedPreferences.getInstance();
    final salt = newSalt();
    await sp.setString(_kSalt, salt);
    await sp.setString(_kHash, hashPin(pin, salt));
    await sp.setBool(_kEnabled, true);
    await sp.setBool(_kBiometric, biometric);
  }

  Future<void> setBiometric(bool v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kBiometric, v);
  }

  /// يتحقق من الرمز. يعيد false إذا لم يكن هناك رمز محفوظ.
  Future<bool> verifyPin(String pin) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final salt = sp.getString(_kSalt) ?? '';
      final hash = sp.getString(_kHash) ?? '';
      if (salt.isEmpty || hash.isEmpty) return false;
      return hashPin(pin, salt) == hash;
    } catch (_) {
      return false;
    }
  }

  /// يطفئ القفل ويمسح الرمز. لا يمسّ المفاتيح ولا المشاريع.
  Future<void> disable() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kEnabled);
    await sp.remove(_kSalt);
    await sp.remove(_kHash);
    await sp.remove(_kBiometric);
  }
}

/// بصمة الرمز: SHA-256 على «الملح:الرمز». دالة نقية، قابلة للاختبار.
String hashPin(String pin, String salt) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

/// ملح عشوائي ١٦ بايت بصيغة hex.
String newSalt([Random? rng]) {
  final r = rng ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// الرمز أربعة أرقام بالضبط.
bool isValidPin(String pin) =>
    pin.length == 4 && RegExp(r'^[0-9]{4}$').hasMatch(pin);
