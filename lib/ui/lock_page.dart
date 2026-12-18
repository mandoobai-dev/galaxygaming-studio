import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../lock.dart';
import '../theme.dart';
import '../l10n.dart';

/// شاشة القفل عند فتح التطبيق: أربعة أرقام، وبصمة إن اختارها.
/// لا حساب ولا خادم — التحقق كله على الجهاز.
class LockPage extends StatefulWidget {
  final Widget next;
  final LockStore store;
  const LockPage({super.key, required this.next, required this.store});

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  String _entered = '';
  String _error = '';
  bool _busy = false;
  bool _bioTried = false;

  /// البصمة مفعّلة في الإعدادات؟ الزر نفسه لا يظهر إن كانت مطفأة —
  /// إطفاؤها يعني لا بصمة، لا زرًّا يعمل رغم الإطفاء.
  bool _bioEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    if (_bioTried) return;
    _bioTried = true;
    final wanted = await widget.store.biometricEnabled();
    if (!mounted) return;
    setState(() => _bioEnabled = wanted);
    if (!wanted) return;
    await _biometric();
  }

  Future<void> _biometric() async {
    if (!_bioEnabled) return;
    final auth = LocalAuthentication();
    try {
      final ok = await auth.authenticate(
        localizedReason: tr('افتح استوديو الألعاب'),
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (ok) _open();
    } catch (_) {
      // الجهاز بلا بصمة أو رفض النظام — يبقى الرمز.
      if (mounted) {
        setState(() => _error = tr('البصمة غير متاحة على هذا الجهاز — استخدم الرمز.'));
      }
    }
  }

  void _open() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, __, ___) => widget.next,
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  Future<void> _press(String d) async {
    if (_busy || _entered.length >= 4) return;
    final next = '$_entered$d';
    setState(() {
      _entered = next;
      _error = '';
    });
    if (next.length == 4) {
      setState(() => _busy = true);
      final ok = await widget.store.verifyPin(next);
      if (!mounted) return;
      if (ok) {
        _open();
        return;
      }
      setState(() {
        _busy = false;
        _entered = '';
        _error = tr('الرمز غير صحيح.');
      });
    }
  }

  void _back() {
    if (_busy || _entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 34, color: kAccent),
                const SizedBox(height: 12),
                Text(tr('استوديو الألعاب مقفول'),
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(tr('أدخل الرمز للمتابعة. التحقق على هذا الجهاز وحده.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: kDim, height: 1.5)),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 7),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _entered.length ? kAccent : Colors.transparent,
                          border: Border.all(
                              color: i < _entered.length ? kAccent : kLine,
                              width: 1.5),
                        ),
                      ),
                  ],
                ),
                SizedBox(
                  height: 26,
                  child: _error.isEmpty
                      ? null
                      : Text(_error,
                          style: const TextStyle(fontSize: 11.5, color: kRed)),
                ),
                _Keypad(onDigit: _press, onBack: _back, enabled: !_busy),
                if (_bioEnabled) ...[
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _busy ? null : _biometric,
                    icon: const Icon(Icons.fingerprint_rounded, size: 18),
                    label:
                        Text(tr('البصمة'), style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBack;
  final bool enabled;
  const _Keypad(
      {required this.onDigit, required this.onBack, required this.enabled});

  @override
  Widget build(BuildContext context) {
    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      return SizedBox(
        width: 78,
        height: 60,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Material(
            color: kCard,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: enabled ? onTap : null,
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 20, color: kDim)
                    : Text(label,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final d in row) key(d, onTap: () => onDigit(d))],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 78, height: 60),
            key('0', onTap: () => onDigit('0')),
            key('', onTap: onBack, icon: Icons.backspace_outlined),
          ],
        ),
      ],
      ),
    );
  }
}
