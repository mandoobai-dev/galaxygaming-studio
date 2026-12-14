import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/engine.dart';
import 'package:game_studio/media.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Recorder implements Transport {
  final List<String> bodies = [];
  @override
  Future<HttpResult> post(
      String url, Map<String, String> headers, String body) async {
    bodies.add(body);
    if (url.contains('anthropic')) {
      return HttpResult(200, '{"content":[{"type":"text","text":"تم"}]}');
    }
    if (url.contains('generativelanguage')) {
      return HttpResult(
          200, '{"candidates":[{"content":{"parts":[{"text":"تم"}]}}]}');
    }
    return HttpResult(200, '{"choices":[{"message":{"content":"تم"}}]}');
  }

  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
  Future<HttpResult> getOnce(String url, Map<String, String> headers) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(
          String url, Map<String, String> headers, String body) async =>
      HttpResult(200, '{}');
}

DeptFile _file(String dept, String name, String kind, {String text = '', String path = ''}) =>
    DeptFile(
        id: name,
        deptId: dept,
        name: name,
        kind: kind,
        path: path,
        bytes: 10,
        text: text);

void main() {
  test('نوع الملف من الامتداد', () {
    expect(kindOf('a.PNG'), 'image');
    expect(kindOf('voice.m4a'), 'audio');
    expect(kindOf('main.dart'), 'text');
    expect(kindOf('project.zip'), 'zip');
    expect(kindOf('x.apk'), 'other');
  });

  test('كل قسم بيقبل الأنواع اللي تناسبه بس', () {
    expect(deptAcceptsKind('art', 'image'), isTrue);
    expect(deptAcceptsKind('art', 'audio'), isFalse);
    expect(deptAcceptsKind('audio', 'audio'), isTrue);
    expect(deptAcceptsKind('code', 'zip'), isTrue);
    expect(deptAcceptsKind('quality', 'image'), isTrue);
  });

  test('نص الزيب بينستخرج من الملفات النصية بس', () {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('lib/main.dart', utf8.encode('void main()')))
      ..addFile(ArchiveFile.bytes('icon.png', [0, 1, 2, 3]));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    final text = textFromZip(bytes);
    expect(text, contains('void main()'));
    expect(text, contains('lib/main.dart'));
    expect(text, isNot(contains('icon.png')));
  });

  test('ملف قسم ما بيوصل لقسم ثاني، والستايل شيت بيوصل لأقسام الواجهات', () {
    final p = Project.create('لعبة', 'فكرة')
        .withFile(_file('art', 'ref.png', 'image'))
        .withFile(_file('code', 'notes.txt', 'text', text: 'ملاحظة كود'))
        .withStyleSheet('ألوان غامقة وشخصيات كبيرة');

    final codePrompt = buildUserPrompt(departmentById('code')!, p, const []);
    expect(codePrompt, contains('ملاحظة كود'));
    expect(codePrompt, isNot(contains('ref.png')));
    expect(codePrompt, contains('ألوان غامقة'));

    final designPrompt = buildUserPrompt(departmentById('design')!, p, const []);
    expect(designPrompt, isNot(contains('ألوان غامقة')));
    expect(designPrompt, isNot(contains('ملاحظة كود')));
  });

  test('بلا ستايل ولا صورة مرجعية، المطالبة بتحذّر إن المخرج عام', () {
    final p = Project.create('لعبة', 'فكرة');
    final art = buildUserPrompt(departmentById('art')!, p, const []);
    expect(art, contains('المخرج سيكون عامًّا'));
  });

  test('الصورة المرفقة بتنبعث كـinline_data لجيميني', () async {
    final tmp = File('${Directory.systemTemp.path}/studio-test-img.png');
    await tmp.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3]);
    final rec = _Recorder();
    final settings = StudioSettings.defaults().copyWith(providers: {
      ProviderKind.gemini: const ProviderConfig(
          kind: ProviderKind.gemini, apiKey: 'k-1234567890', model: 'gemini-2.0-flash'),
    });
    var p = Project.create('لعبة', 'فكرة')
        .withFile(_file('art', 'ref.png', 'image', path: tmp.path));
    p = await StudioEngine(rec).run(p, settings, only: 'art');
    final bodies = rec.bodies.join('\n');
    expect(bodies, contains('inline_data'));
    await tmp.delete();
  });

  test('ديفسيك ما بياخذ صور — الملف بينذكر بالاسم بس', () async {
    final tmp = File('${Directory.systemTemp.path}/studio-test-img2.png');
    await tmp.writeAsBytes([137, 80, 78, 71]);
    final rec = _Recorder();
    final settings = StudioSettings.defaults().copyWith(providers: {
      ProviderKind.deepseek: const ProviderConfig(
          kind: ProviderKind.deepseek, apiKey: 'k-1234567890', model: 'deepseek-chat'),
    });
    var p = Project.create('لعبة', 'فكرة')
        .withFile(_file('art', 'ref.png', 'image', path: tmp.path));
    p = await StudioEngine(rec).run(p, settings, only: 'art');
    expect(rec.bodies.join('\n'), isNot(contains('inline_data')));
    await tmp.delete();
  });
}
