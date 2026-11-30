// 真实教务系统诊断：只读取环境变量，不把账号密码写入文件。
// 用法：JWXT_USER=学号 JWXT_PASS=密码 dart run tool/real_probe.dart
import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/errors.dart';
import 'package:yanli_campus/jwxt/parsers.dart';
import 'package:yanli_campus/jwxt/service.dart';

String _title(String html) {
  try {
    return html_parser.parse(html).querySelector('title')?.text.trim() ?? '';
  } catch (_) {
    return '';
  }
}

bool _has(String html, String pattern) => RegExp(pattern).hasMatch(html);

void _describe(String label, JwxtResponse res, int index) {
  final html = res.text;
  stdout.writeln(
    '$label status=${res.statusCode} uri=${res.uri} '
    'bytes=${res.bytes.length} type=${res.contentType} title=${_title(html)}',
  );
  stdout.writeln(
    '  markers xnxqh=${_has(html, 'xnxqh')} kbtable=${_has(html, 'kbtable')} '
    'kbgrid=${_has(html, 'kbgrid_table')} kbcontent=${_has(html, 'kbcontent')} '
    'login=${_has(html, 'login_slogin')}',
  );
  final file = File('/tmp/jwxt-probe-$index.html');
  file.writeAsStringSync(html);
  stdout.writeln('  saved=${file.path}');
}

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

    final menu = await client.get(
      '/jwglxt/xtgl/index_initMenu.html',
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );
    File('/tmp/jwxt-menu.html').writeAsStringSync(menu.text);
    stdout.writeln(
      'MENU status=${menu.statusCode} bytes=${menu.bytes.length} '
      'type=${menu.contentType} title=${_title(menu.text)} saved=/tmp/jwxt-menu.html',
    );
    final menuDoc = html_parser.parse(menu.text);
    for (final a in menuDoc.querySelectorAll('a[href]')) {
      final text = a.text.trim();
      final href = a.attributes['href'] ?? '';
      if (RegExp(r'校历|日历|周历|课表|学期').hasMatch('$text $href')) {
        stdout.writeln('  MENU_LINK [$text] $href');
      }
    }
    for (final m in RegExp(r'校历|教学日历|周历').allMatches(menu.text)) {
      final start = m.start - 80 < 0 ? 0 : m.start - 80;
      final end = m.end + 160 > menu.text.length ? menu.text.length : m.end + 160;
      stdout.writeln('  MENU_TEXT ...${menu.text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ')}...');
    }

    final menuJson = await client.postForm(
      '/jwglxt/xtgl/index_cxMenuList.html',
      const {},
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );
    File('/tmp/jwxt-menu.json').writeAsStringSync(menuJson.text);
    stdout.writeln(
      'MENU_JSON status=${menuJson.statusCode} bytes=${menuJson.bytes.length} '
      'type=${menuJson.contentType}',
    );
    try {
      final data = jsonDecode(menuJson.text);
      void walk(dynamic node, String prefix) {
        if (node is Map) {
          final name = '${node['name'] ?? ''}';
          final url = '${node['url'] ?? ''}';
          final gnmkdm = '${node['gnmkdm'] ?? ''}';
          if (name.isNotEmpty) {
            final line = '$prefix$name | $url | $gnmkdm';
            if (RegExp(r'校历|日历|周历|校|学期').hasMatch(line)) {
              stdout.writeln('  MENU_JSON_ITEM $line');
            }
          }
          final children = node['children'];
          if (children is List) {
            for (final child in children) {
              walk(child, '$prefix  ');
            }
          }
        }
      }
      walk(data, '');
    } catch (e) {
      stdout.writeln('  MENU_JSON_PARSE_ERROR $e');
    }

    final kb = await client.postForm(
      '/jwglxt/kbcx/xskbcx_cxXsgrkb.html',
      const {'xnm': '2026', 'xqm': '3', 'kzlx': 'ck', 'xsdm': '', 'kclbdm': '', 'kclxdm': ''},
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );
    File('/tmp/jwxt-schedule.json').writeAsStringSync(kb.text);
    stdout.writeln(
      'KB_JSON status=${kb.statusCode} bytes=${kb.bytes.length} '
      'type=${kb.contentType} saved=/tmp/jwxt-schedule.json',
    );
    stdout.writeln('KB_JSON_HEAD ${kb.text.length > 400 ? kb.text.substring(0, 400) : kb.text}');
    try {
      final data = jsonDecode(kb.text);
      if (data is Map) {
        stdout.writeln('KB_JSON_KEYS ${data.keys.join(',')}');
        final xsxx = data['xsxx'];
        if (xsxx is Map) {
          stdout.writeln('KB_XSXX ${xsxx.entries.take(12).map((e) => '${e.key}=${e.value}').join(' | ')}');
        }
        for (final key in ['kbList', 'xsbjList', 'xqbzxxszList']) {
          final value = data[key];
          if (value is List) {
            stdout.writeln('KB_$key count=${value.length}');
            if (value.isNotEmpty && value.first is Map) {
              stdout.writeln('KB_${key}_FIELDS ${(value.first as Map).keys.join(',')}');
              stdout.writeln('KB_${key}_FIRST ${value.first}');
            }
          }
        }
      }
    } catch (e) {
      stdout.writeln('KB_JSON_PARSE_ERROR $e');
    }

    final scheduleCandidates = [
      '/jwglxt/kbcx/xskbcx_cxXskbcxIndex.html?gnmkdm=N253508&layout=default',
      '/jwglxt/kbcx/xskbcx_cxXskbcxIndex.html',
      ...schedulePaths,
    ];
    var index = 0;
    for (final path in scheduleCandidates) {
      index++;
      try {
        final res = await client.get(
          path,
          referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
        );
        _describe('SCHEDULE[$index] $path', res, index);
        try {
          final parsed = parseSchedule(res.text);
          stdout.writeln(
            '  parsed courses=${parsed.courses.length} empty=${parsed.empty} '
            'sections=${parsed.sections.length} days=${parsed.days.length} '
            'warning=${parsed.warning}',
          );
        } catch (e, st) {
          stdout.writeln('  PARSE_ERROR $e\n$st');
        }
      } on JwxtException catch (e) {
        stdout.writeln('SCHEDULE[$index] FAILED ${e.code}: ${e.message}');
      }
    }

    List<String> calendarPaths = const [];
    try {
      calendarPaths = await discoverCalendarPaths(client);
      stdout.writeln('CALENDAR_PATHS ${calendarPaths.length}');
      for (final extra in [
        '/jwglxt/xlcx/xlcx_cxXlIndex.html?gnmkdm=N2151&layout=default',
        '/jwglxt/xlcx/xlcx_cxXl.html',
      ]) {
        if (!calendarPaths.contains(extra)) calendarPaths = [...calendarPaths, extra];
      }
      for (final path in calendarPaths) {
        index++;
        try {
          final res = await client.get(
            path,
            referer: client
                .absolute('/jwglxt/xtgl/index_initMenu.html')
                .toString(),
          );
          _describe('CALENDAR[$index] $path', res, index);
          final parsed = parseCalendarPage(res.text, res.uri.toString());
          stdout.writeln(
            '  parsed kind=${parsed?.kind} title=${parsed?.title} '
            'rows=${parsed?.rows.length} cols=${parsed?.columns.length} '
            'image=${parsed?.remoteUrl}',
          );
        } on JwxtException catch (e) {
          stdout.writeln('CALENDAR[$index] FAILED ${e.code}: ${e.message}');
        }
      }
    } on JwxtException catch (e) {
      stdout.writeln('CALENDAR_DISCOVERY FAILED ${e.code}: ${e.message}');
    }

    try {
      final calendar = await fetchCalendar(client);
      stdout.writeln(
        'FETCH_CALENDAR kind=${calendar.kind} title=${calendar.title} '
        'rows=${calendar.rows.length} cols=${calendar.columns.length} '
        'termStart=${calendar.termStartDate} url=${calendar.remoteUrl}',
      );
    } on JwxtException catch (e) {
      stdout.writeln('FETCH_CALENDAR FAILED ${e.code}: ${e.message}');
    }
  } on JwxtException catch (e, st) {
    stdout.writeln('FAILED ${e.code}: ${e.message}');
    stdout.writeln(st);
  } catch (e, st) {
    stdout.writeln('FAILED $e');
    stdout.writeln(st);
  } finally {
    client.close();
  }
}
