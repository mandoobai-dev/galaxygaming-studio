// تنظيف مجلد المشروع قبل الكتابة: ملفات الأمس لا تفشل بناء اليوم.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_studio/github.dart';
import 'package:game_studio/net.dart';

class _Gh implements Transport {
  _Gh();
  final List<String> posted = [];
  final List<String> gets = [];
  Map<String, dynamic>? treeBody;

  @override
  Future<HttpResult> get(String url, Map<String, String> h) async {
    gets.add(url);
    if (url.contains('/git/ref/heads/')) {
      return HttpResult(200, jsonEncode({'object': {'sha': 'commit1'}}));
    }
    if (url.contains('/git/commits/commit1')) {
      return HttpResult(200, jsonEncode({'tree': {'sha': 'tree1'}}));
    }
    if (url.contains('/git/trees/tree1?recursive=1')) {
      return HttpResult(200, jsonEncode({
        'tree': [
          {'path': 'games/calc/lib/main.dart', 'type': 'blob', 'sha': 'b1'},
          {'path': 'games/calc/lib/old_calculator.dart', 'type': 'blob', 'sha': 'b2'},
          {'path': 'games/calc/lib/sub/old_page.dart', 'type': 'blob', 'sha': 'b3'},
          {'path': 'games/calc/tool/apply_signing.py', 'type': 'blob', 'sha': 'b4'},
          {'path': 'games/other/lib/x.dart', 'type': 'blob', 'sha': 'b5'},
        ]
      }));
    }
    return HttpResult(200, '{}');
  }

  @override
  Future<HttpResult> getOnce(String u, Map<String, String> h) async =>
      HttpResult(200, '{}');

  @override
  Future<HttpResult> post(String url, Map<String, String> h, String body) async {
    posted.add(url);
    if (url.endsWith('/git/blobs')) {
      return HttpResult(201, jsonEncode({'sha': 'blob-${posted.length}'}));
    }
    if (url.endsWith('/git/trees')) {
      treeBody = jsonDecode(body) as Map<String, dynamic>;
      return HttpResult(201, jsonEncode({'sha': 'tree2'}));
    }
    if (url.endsWith('/git/commits')) {
      return HttpResult(201, jsonEncode({'sha': 'commit2'}));
    }
    if (url.contains('/git/refs')) {
      return HttpResult(201, jsonEncode({'ref': 'refs/heads/main'}));
    }
    return HttpResult(200, '{}');
  }

  @override
  Future<HttpResult> patch(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
  @override
  Future<HttpResult> put(String u, Map<String, String> h, String b) async =>
      HttpResult(200, '{}');
}

void main() {
  test('ملفات lib القديمة تُحذف، وtool وغير المشروع تبقى', () async {
    final t = _Gh();
    final client = GitHubClient(t, 'tok');
    await client.commitFiles(
      'owner/repo',
      {'games/calc/lib/main.dart': 'void main() {}'},
      message: 'm',
      pruneUnder: 'games/calc/lib/',
    );
    final tree = (t.treeBody!['tree'] as List).cast<Map<String, dynamic>>();
    final deleted = tree.where((e) => e['sha'] == null).map((e) => e['path']).toList();
    expect(deleted, contains('games/calc/lib/old_calculator.dart'));
    expect(deleted, contains('games/calc/lib/sub/old_page.dart'));
    expect(deleted, isNot(contains('games/calc/lib/main.dart')));
    expect(deleted, isNot(contains('games/calc/tool/apply_signing.py')));
    expect(deleted, isNot(contains('games/other/lib/x.dart')));
    expect(tree.any((e) => e['path'] == 'games/calc/lib/main.dart' && e['sha'] != null), isTrue);
  });
}
