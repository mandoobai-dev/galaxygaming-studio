import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'l10n.dart';

/// كلام بيتحوّل نص على الجهاز نفسه — بلا خدمة سحابية وبلا مفتاح.
class VoiceInput {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  String? lastError;

  bool get listening => _stt.isListening;

  /// بياسترجاع false إذا الجهاز ما عنده محرّك تعرّف كلام.
  Future<bool> init() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onError: (e) => lastError = e.errorMsg,
      );
    } catch (e) {
      lastError = '$e';
      _ready = false;
    }
    return _ready;
  }

  /// بيسمع بالعربي وياسترجاع النص مع كل تحديث حتى يراه المستخدم ويعدّله.
  Future<void> listen({
    required void Function(String text, bool finalResult) onText,
    void Function(String error)? onError,
  }) async {
    final ok = await init();
    if (!ok) {
      onError?.call(tr('الجهاز لا يحتوي على محرّك تعرّف كلام مثبّت.'));
      return;
    }
    await _stt.listen(
      localeId: 'ar_EG',
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
    );
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }
}

/// يدمج كلامًا مُملًى جديدًا مع النص الموجود قبل بدء الاستماع:
/// المايك يُكمل ما كتبه المستخدم، لا يمسحه. النتائج الجزئية تستبدل
/// الجزء المُملًى وحده لأن [base] ثابت منذ بدء الاستماع.
String mergeDictation(String base, String spoken) {
  final b = base.trimRight();
  final s = spoken.trim();
  if (s.isEmpty) return base;
  if (b.isEmpty) return s;
  return '$b $s';
}

/// كلام من الجهاز — بيقرو الجواب، وبيمنع قراءة الكود.
class VoiceOutput {
  final FlutterTts _tts = FlutterTts();
  bool _hasArabic = false;
  bool _checked = false;
  bool speaking = false;

  Future<bool> hasArabicVoice() async {
    if (_checked) return _hasArabic;
    _checked = true;
    try {
      final langs = await _tts.getLanguages;
      if (langs is List) {
        _hasArabic = langs.any((l) => l.toString().toLowerCase().startsWith('ar'));
      }
    } catch (_) {
      _hasArabic = false;
    }
    return _hasArabic;
  }

  Future<String?> speak(String text, {required bool isCode}) async {
    if (!await hasArabicVoice()) {
      return tr('الجهاز لا يحتوي على صوت عربي مثبّت. ثبّت صوتًا عربيًّا من إعدادات النظام، ' 'وإلا خرجت القراءة بصوت إنجليزي يقرأ العربية خطأً.');
    }
    try {
      await _tts.stop();
      await _tts.setLanguage('ar');
      await _tts.setSpeechRate(0.45);
      speaking = true;
      await _tts.speak(isCode ? codeSummary(text) : cleanForSpeech(text));
      return null;
    } catch (e) {
      return tr('تعذّر القراءة: $e');
    }
  }

  Future<void> stop() async {
    speaking = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// إذا الجواب كود، ما بينقرأ — بينقرأ ملخص قصير وبيقول إنه ملخص.
String codeSummary(String text) {
  final lines = text.split('\n').where((l) => l.trim().isNotEmpty).length;
  final firstFile = RegExp(r'[\w/\-]+\.(dart|kt|java|py|js|ts|yaml|json)')
      .allMatches(text)
      .map((m) => m.group(0)!)
      .toSet()
      .take(4)
      .join(tr('، '));
  final b = StringBuffer(tr('هذا الجواب كود، فسأقول ملخّصًا صوتيًّا بدل قراءته كاملًا. '));
  b.write(tr('يحتوي على نحو ${lines} سطرًا. '));
  if (firstFile.isNotEmpty) b.write(tr('الملفات المذكورة: $firstFile. '));
  b.write(tr('افتح النص وراجعه.'));
  return b.toString();
}

/// يجهّز النص للقراءة: يإزالة الرموز اللي بتخرب النطق.
String cleanForSpeech(String text) {
  var t = text.replaceAll(RegExp(r'[#*_`>|-]{1,}'), ' ');
  t = t.replaceAll(RegExp(r'https?://\S+'), tr('رابط'));
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > 1200 ? '${t.substring(0, 1200)}…' : t;
}

/// الجواب كود ولا نص عادي؟
bool looksLikeCode(String text) {
  final signals = [
    RegExp(r'```'),
    RegExp(r'\bvoid main\s*\('),
    RegExp(r'\bclass\s+\w+'),
    RegExp('import\\s+package:'),
    RegExp(r';\s*$', multiLine: true),
  ];
  return signals.where((r) => r.hasMatch(text)).length >= 2;
}

@visibleForTesting
String codeSummaryForTest(String t) => codeSummary(t);
