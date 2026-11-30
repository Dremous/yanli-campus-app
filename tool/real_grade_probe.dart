// 真实教务系统成绩接口诊断：只读环境变量，不输出密码。
import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:yanli_campus/jwxt/client.dart';

Future<void> main() async {
  final user = Platform.environment['JWXT_USER'] ?? '';
  final pass = Platform.environment['JWXT_PASS'] ?? '';
  if (user.isEmpty || pass.isEmpty) {
    stderr.writeln('缺少 JWXT_USER / JWXT_PASS');
    exitCode = 2;
    return;
  }
  final client = JwxtClient();
  try {
    final profile = await client.login(user, pass);
    stdout.writeln('LOGIN_OK xh=${profile.xh} xm=${profile.xm}');

    final res = await client.get(
      '/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default',
      referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
    );
    File('/tmp/jwxt-grade.html').writeAsStringSync(res.text);
    final doc = html_parser.parse(res.text);
    stdout.writeln(
      'GRADE_PAGE status=${res.statusCode} bytes=${res.bytes.length} '
      'type=${res.contentType} title=${doc.querySelector('title')?.text.trim()} '
      'saved=/tmp/jwxt-grade.html',
    );
    stdout.writeln(
      'FORMS ${doc.querySelectorAll('form').map((f) => '${f.attributes['id']}:${f.attributes['action']}:${f.attributes['method']}').join(' | ')}',
    );
    for (final a in doc.querySelectorAll('a[href]')) {
      final text = a.text.trim();
      final href = a.attributes['href'] ?? '';
      if (RegExp(r'成绩|成绩单|绩点|统计').hasMatch('$text $href')) {
        stdout.writeln('LINK [$text] $href');
      }
    }
    for (final s in doc.querySelectorAll('script[src]')) {
      final src = s.attributes['src'] ?? '';
      if (RegExp(r'cj|grad|score|cx').hasMatch(src)) {
        stdout.writeln('SCRIPT $src');
      }
    }
    for (final query in [
      {'xnm': '2026', 'xqm': '3'},
      {'xnm': '', 'xqm': ''},
    ]) {
      final res = await client.postForm(
        '/jwglxt/cjcx/cjcx_cxXsgrcj.html?doType=query',
        {
          ...query,
          'sfzgcj': '',
          'cxbkjgcj': '',
          'kcbj': '',
          'pkey': '',
          'zd_fzdm': 'N305005-xs',
        },
        referer: client.absolute(
          '/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default',
        ).toString(),
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );
      final name = query['xnm']!.isEmpty ? 'all' : 'current';
      File('/tmp/jwxt-grade-$name.json').writeAsStringSync(res.text);
      stdout.writeln(
        'GRADE_JSON[$name] status=${res.statusCode} bytes=${res.bytes.length} '
        'type=${res.contentType} saved=/tmp/jwxt-grade-$name.json',
      );
      stdout.writeln(
        'GRADE_JSON_HEAD[$name] ${res.text.length > 500 ? res.text.substring(0, 500) : res.text}',
      );
    }

    for (final sel in doc.querySelectorAll('select')) {
      final id = sel.attributes['id'] ?? '';
      final name = sel.attributes['name'] ?? '';
      if (RegExp(r'xnm|xqm|cj|cx|query|year|term', caseSensitive: false).hasMatch('$id $name')) {
        final opts = sel.querySelectorAll('option').map((o) => '${o.attributes['value']}:${o.text.trim()}:${o.attributes.containsKey('selected')}').toList();
        stdout.writeln('SELECT $id/$name ${opts.take(8).join(',')}');
      }
    }
  } finally {
    client.close();
  }
}
