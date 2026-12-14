import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/model.dart';
import 'package:game_studio/net.dart';

class _Gh implements Transport {
  final List<String> urls = [];
  @override
  Future<HttpResult> get(String url, Map<String, String> headers) async {
    urls.add(url);
    if (url.contains('/contents/projects/a.json')) {
      final p = Project.create('برج', 'فكرة').withDirection('code', 'أبسط');
      return HttpResult(
          200,
          jsonEncode({
            'content': base64Encode(utf8.encode(p.encode())),
            'encoding': 'base64',
          }));
    }
    if (url.contains('/contents/projects')) {
      return HttpResult(200, jsonEncode([
        {'name': 'a.json', 'path': 'projects/a.json'},
        {'name': 'b.json', 'path': 'projects/b.json'},
        {'name': 'notes.txt', 'path': 'projects/notes.txt'},
      ]));
    }
    return HttpResult(404, '{}');
  }

  @override
  Future<HttpResult> post(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

void main() {
  test('المشاريع المحفوظة بتنقرأ من المستودع', () async {
    final t = _Gh();
    final client = GitHubClient(t, 'tok');
    final paths = await client.listProjectFiles('me/repo');
    expect(paths, ['projects/a.json', 'projects/b.json']);
    final text = await client.fileText('me/repo', 'projects/a.json');
    expect(text, isNotNull);
    final p = Project.decode(text!);
    expect(p.title, 'برج');
    expect(p.directionFor('code'), 'أبسط');
  });

  test('خطة البناء بتشمل بيانات المشروع عشان تنسترجع', () {
    final plan = planRepoFiles(
        '```dart\nvoid main() { runApp(Container()); }\n```', 'demo',
        projectJson: Project.create('برج', 'فكرة').encode());
    expect(plan.ok, isTrue);
    expect(plan.files.containsKey('projects/demo.json'), isTrue);
    final back = Project.decode(plan.files['projects/demo.json']!);
    expect(back.title, 'برج');
  });

  test('بلا projectJson ما في ملف مشروع', () {
    final plan = planRepoFiles(
        '```dart\nvoid main() { runApp(Container()); }\n```', 'demo');
    expect(plan.files.keys.any((k) => k.startsWith('projects/')), isFalse);
  });
}
