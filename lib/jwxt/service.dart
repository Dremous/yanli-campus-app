import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../core/term.dart';
import '../models/models.dart';
import 'client.dart';
import 'errors.dart';
import 'parsers.dart';

const schedulePaths = [
  '/jwglxt/kbcx/xskbcx_cxXskbcxIndex.html?gnmkdm=N253508&layout=default',
  '/jwglxt/xskb/xskb_list.do?gnmkdm=N253506&layout=default',
  '/jwglxt/xskb/xskb_list.do',
];

const calendarCandidates = [
  '/jwglxt/xlcx/xlcx_cxXl.html?gnmkdm=N2151&layout=default',
  '/jwglxt/xtgl/xl_cxXl.html?gnmkdm=N2151&layout=default',
  '/jwglxt/xl/xl_cxXl.html?gnmkdm=N2151&layout=default',
  '/jwglxt/xlxq/xlxq_cxXlxq.html?gnmkdm=N2151&layout=default',
  '/jwglxt/jxgl/xl_cxXl.html?gnmkdm=N2151&layout=default',
];

const _sessionExpiredMessage = '登录状态已失效，请重新登录';

Never _sessionExpired() =>
    throw JwxtException('SESSION_EXPIRED', _sessionExpiredMessage);

void _ensureSession(JwxtClient client, JwxtResponse res) {
  if (client.isLoginResponse(res)) _sessionExpired();
}

Element? _closestForm(Element el) {
  Node? p = el.parent;
  while (p != null) {
    if (p is Element && p.localName == 'form') return p;
    p = p.parent;
  }
  return null;
}

Future<ScheduleData> loadSchedule(
  JwxtClient client, {
  String? semester,
  Profile? profile,
  String? termStartOverride,
  bool demo = false,
}) async {
  final tried = <String>[];

  // 正方 V-9.0（烟台理工学院当前版本）走 JSON 接口，不再依赖 kbtable。
  try {
    final v9 = await _loadScheduleV9(
      client,
      semester: semester,
      profile: profile,
      termStartOverride: termStartOverride,
    );
    if (v9 != null) return v9;
    tried.add('V9 个人课表接口未返回可用数据');
  } on JwxtException catch (e) {
    if (e.code == 'SESSION_EXPIRED') rethrow;
    tried.add('V9 个人课表接口：$e');
  } catch (e) {
    tried.add('V9 个人课表接口：$e');
  }

  for (final path in schedulePaths) {
    final res = await client.get(
      path,
      referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
    );
    _ensureSession(client, res);
    if (res.statusCode != 200) {
      tried.add('$path -> HTTP ${res.statusCode}');
      continue;
    }
    var pageHtml = res.text;
    if (!RegExp(r'xnxqh|kbtable|kbgrid_table|kbcontent').hasMatch(pageHtml)) {
      tried.add('$path -> 页面无课表结构');
      continue;
    }

    final doc = html_parser.parse(pageHtml);
    final semesters = parseSemesters(doc);
    final pageCurrent = semesters.where((s) => s.selected).isNotEmpty
        ? semesters.firstWhere((s) => s.selected)
        : (semesters.isNotEmpty ? semesters.first : null);
    final today = currentAcademicSemester(DateTime.now()).value;
    Semester? requested;
    if (semester != null && semester.isNotEmpty) {
      for (final item in semesters) {
        if (item.value == semester) {
          requested = item;
          break;
        }
      }
    } else {
      for (final item in semesters) {
        if (item.value == today) {
          requested = item;
          break;
        }
      }
    }
    final target = requested ?? pageCurrent;
    final hasTable = RegExp(r'kbtable|kbgrid_table|kbcontent')
        .hasMatch(pageHtml);

    if (target != null &&
        (pageCurrent == null || pageCurrent.value != target.value)) {
      final submitted = await _submitScheduleForm(
        client,
        doc,
        res.uri.toString(),
        target.value,
      );
      if (submitted != null) _ensureSession(client, submitted);
      if (submitted != null &&
          RegExp(r'kbtable|kbgrid_table|kbcontent').hasMatch(submitted.text)) {
        pageHtml = submitted.text;
      }
    } else if (!hasTable && semesters.isNotEmpty) {
      final fallback = (target ?? semesters.first).value;
      final submitted = await _submitScheduleForm(
        client,
        doc,
        res.uri.toString(),
        fallback,
      );
      if (submitted != null) _ensureSession(client, submitted);
      if (submitted != null &&
          RegExp(r'kbtable|kbgrid_table|kbcontent').hasMatch(submitted.text)) {
        pageHtml = submitted.text;
      }
    }

    final parsed = parseSchedule(pageHtml);
    final currentSemester =
        target ?? (semesters.isNotEmpty ? semesters.first : null);
    final isCurrentSemester =
        currentSemester?.isCurrentAt(DateTime.now()) ?? false;

    var termStart = isCurrentSemester ? (termStartOverride ?? '') : '';
    if (termStart.isEmpty) {
      try {
        final cal = await fetchCalendar(
          client,
          semesterLabel: currentSemester?.label,
        );
        termStart = cal.termStartDate;
      } catch (_) {
        termStart = '';
      }
    }

    final start = termStart.isEmpty ? null : parseDate(termStart);
    final currentWeek = isCurrentSemester && start != null
        ? weekOfTerm(start)
        : 0;

    return ScheduleData(
      semesters: semesters,
      currentSemester: currentSemester,
      days: parsed.days,
      sections: parsed.sections,
      courses: parsed.courses,
      empty: parsed.empty,
      warning: parsed.warning,
      termStartDate: termStart,
      currentWeek: currentWeek,
      fetchedAt: DateTime.now(),
      profile: profile,
      demo: demo,
    );
  }

  throw JwxtException(
    'SCHEDULE_PAGE_FAILED',
    '未能打开课表页面，可能是账号角色无权限或页面模板已变化。${tried.isNotEmpty ? '（${tried.join('；')}）' : ''}',
  );
}

Future<ScheduleData?> _loadScheduleV9(
  JwxtClient client, {
  String? semester,
  Profile? profile,
  String? termStartOverride,
}) async {
  const landing =
      '/jwglxt/kbcx/xskbcx_cxXskbcxIndex.html?gnmkdm=N253508&layout=default';
  final res = await client.get(
    landing,
    referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
  );
  _ensureSession(client, res);
  if (res.statusCode != 200) return null;

  final doc = html_parser.parse(res.text);
  final semesters = parseSemestersV9(doc);
  if (semesters.isEmpty) return null;

  Semester? selected;
  if (semester != null && semester.isNotEmpty) {
    for (final item in semesters) {
      if (item.value == semester) {
        selected = item;
        break;
      }
    }
  }
  final today = currentAcademicSemester(DateTime.now()).value;
  if (selected == null) {
    for (final item in semesters) {
      if (item.value == today) {
        selected = item;
        break;
      }
    }
  }
  selected ??= semesters.where((s) => s.selected).isNotEmpty
      ? semesters.firstWhere((s) => s.selected)
      : semesters.first;

  final parts = selected.value.split('|');
  if (parts.length != 2) return null;
  final xnm = parts[0];
  final xqm = parts[1];

  // 部分年份/学期在 V9 页面里显示正常，但接口只接受另一种编码。
  // 先按页面原值查询；只有在结果为空或解析失败时才尝试兼容编码。
  final yearCandidates = <String>[xnm];
  final yearNumber = int.tryParse(xnm);
  if (yearNumber != null) yearCandidates.add('$yearNumber-${yearNumber + 1}');
  final termCandidates = <String>[xqm];
  if (selected.termNumber == 1) termCandidates.add('1');
  if (selected.termNumber == 2) termCandidates.add('2');

  ParsedSchedule? parsed;
  for (final year in yearCandidates) {
    for (final term in termCandidates) {
      final ajax = await client.postForm(
        '/jwglxt/kbcx/xskbcx_cxXsgrkb.html',
        {
          'xnm': year,
          'xqm': term,
          'kzlx': 'ck',
          'xsdm': '',
          'kclbdm': '',
          'kclxdm': '',
        },
        referer: res.uri.toString(),
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );
      _ensureSession(client, ajax);
      if (ajax.statusCode != 200) continue;
      final candidate = parseScheduleJson(ajax.text);
      if (candidate == null) continue;
      parsed = candidate;
      if (candidate.courses.isNotEmpty) break;
    }
    if (parsed != null && parsed.courses.isNotEmpty) break;
  }
  if (parsed == null) return null;

  final xh = parsed.studentId.isNotEmpty
      ? parsed.studentId
      : (profile?.xh ?? '');
  final xm = parsed.studentName.isNotEmpty
      ? parsed.studentName
      : (profile?.xm ?? '');
  final student = parsed.studentProfile;
  String mergeText(String? incoming, String? current) =>
      incoming != null && incoming.isNotEmpty ? incoming : (current ?? '');
  final mergedProfile = Profile(
    xh: xh,
    xm: xm,
    demo: profile?.demo ?? false,
    gender: mergeText(student?.gender, profile?.gender),
    college: mergeText(student?.college, profile?.college),
    major: mergeText(student?.major, profile?.major),
    className: mergeText(student?.className, profile?.className),
    gradeYear: mergeText(student?.gradeYear, profile?.gradeYear),
    enrollmentDate: mergeText(student?.enrollmentDate, profile?.enrollmentDate),
    studentStatus: mergeText(student?.studentStatus, profile?.studentStatus),
  );

  final isCurrentSemester = selected.isCurrentAt(DateTime.now());
  var termStart = isCurrentSemester ? (termStartOverride ?? '') : '';
  if (termStart.isEmpty) {
    termStart = _knownTermStart(selected) ?? '';
  }
  if (termStart.isEmpty) {
    try {
      final cal = await fetchCalendar(client, semesterLabel: selected.label);
      termStart = cal.termStartDate;
    } on JwxtException catch (e) {
      if (e.code == 'SESSION_EXPIRED') rethrow;
      termStart = '';
    } catch (_) {
      termStart = '';
    }
  }

  final start = termStart.isEmpty ? null : parseDate(termStart);
  final currentWeek = isCurrentSemester && start != null
      ? weekOfTerm(start)
      : 0;

  return ScheduleData(
    semesters: semesters,
    currentSemester: selected,
    days: parsed.days,
    sections: parsed.sections,
    courses: parsed.courses,
    empty: parsed.empty,
    warning: parsed.warning,
    termStartDate: termStart,
    currentWeek: currentWeek,
    fetchedAt: DateTime.now(),
    profile: mergedProfile,
  );
}

String? _knownTermStart(Semester semester) {
  const starts = {
    '2026|3': '2026-08-31',
    '2026|12': '2027-03-09',
    '2025|3': '2025-09-01',
    '2025|12': '2026-02-23',
  };
  return starts[semester.value];
}

Future<JwxtResponse?> _submitScheduleForm(
  JwxtClient client,
  Document doc,
  String pageUrl,
  String semester,
) async {
  final select =
      doc.querySelector('select#xnxqh') ??
      doc.querySelector('select[name="xnxqh"]');
  if (select == null) return null;
  final form = _closestForm(select);
  if (form == null) return null;

  final params = <String, String>{};
  for (final el in form.querySelectorAll('input,select,textarea')) {
    final name = el.attributes['name'];
    if (name == null || name.isEmpty) continue;
    if (el.localName == 'input') {
      final type = (el.attributes['type'] ?? 'text').toLowerCase();
      if (const ['button', 'submit', 'reset', 'file', 'image'].contains(type)) {
        continue;
      }
      if (const ['checkbox', 'radio'].contains(type) &&
          !el.attributes.containsKey('checked')) {
        continue;
      }
      params[name] = el.attributes['value'] ?? '';
    } else if (el.localName == 'select') {
      final selected =
          el.querySelector('option[selected]') ?? el.querySelector('option');
      params[name] = selected == null
          ? ''
          : (selected.attributes['value'] ?? selected.text.trim());
    } else if (el.localName == 'textarea') {
      params[name] = el.text;
    }
  }
  params['xnxqh'] = semester;

  final action = form.attributes['action'];
  final actionUrl = action == null || action.isEmpty
      ? pageUrl
      : client.absolute(action).toString();
  final method = (form.attributes['method'] ?? 'get').toUpperCase();

  if (method == 'POST') {
    return client.postForm(actionUrl, params, referer: pageUrl);
  }

  final uri = Uri.parse(actionUrl).replace(
    queryParameters: {...Uri.parse(actionUrl).queryParameters, ...params},
  );
  return client.get(uri.toString(), referer: pageUrl);
}

bool _walkMenu(dynamic node, List<Map<String, String>> out) {
  if (node is List) {
    for (final n in node) {
      _walkMenu(n, out);
    }
    return false;
  }
  if (node is! Map) return false;
  final label =
      node['name'] ??
      node['mc'] ??
      node['menuName'] ??
      node['title'] ??
      node['text'] ??
      node['menuname'];
  final url =
      node['url'] ??
      node['menuUrl'] ??
      node['href'] ??
      node['link'] ??
      node['menu_url'];
  if (label is String && url is String && RegExp(r'校历|教学日历').hasMatch(label)) {
    out.add({
      'label': label,
      'url': url,
      'gnmkdm': '${node['gnmkdm'] ?? node['gn'] ?? node['menuCode'] ?? ''}',
    });
  }
  for (final value in node.values) {
    _walkMenu(value, out);
  }
  return false;
}

List<String> _menuCandidatesFromHtml(String html) {
  final out = <String>[];
  for (final m in RegExp(
    r"clickMenu\('([^']*)','([^']*)','([^']*)'",
  ).allMatches(html)) {
    final label = m.group(3) ?? '';
    final url = m.group(2) ?? '';
    if (url.isNotEmpty && RegExp(r'校历|教学日历').hasMatch(label)) {
      out.add(url);
    }
  }
  for (final m in RegExp(
    r'<a[^>]+href="([^"]+)"[^>]*>([^<]{0,30})</a>',
  ).allMatches(html)) {
    if (RegExp(r'校历|教学日历').hasMatch(m.group(2)!)) out.add(m.group(1)!);
  }
  return out;
}

Future<List<String>> discoverCalendarPaths(JwxtClient client) async {
  final raw = <Map<String, String>>[];
  var menuLoaded = false;

  try {
    final res = await client.postForm(
      '/jwglxt/xtgl/index_cxMenuList.html',
      const {},
      headers: {
        'X-Requested-With': 'XMLHttpRequest',
        'Accept': 'application/json, text/javascript, */*; q=0.01',
      },
    );
    _ensureSession(client, res);
    final text = res.text.trim();
    if (res.statusCode == 200 &&
        (text.startsWith('{') || text.startsWith('['))) {
      try {
        _walkMenu(jsonDecode(text), raw);
        menuLoaded = true;
      } catch (_) {
        // 菜单不是合法 JSON，继续尝试 HTML
      }
    }
  } on JwxtException catch (e) {
    if (e.code == 'SESSION_EXPIRED') rethrow;
    // 菜单接口拿不到时继续尝试 HTML 兜底
  } catch (_) {
    // 菜单接口拿不到时继续尝试 HTML 兜底
  }

  if (!menuLoaded) {
    try {
      final res = await client.get(
        '/jwglxt/xtgl/index_initMenu.html',
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );
      _ensureSession(client, res);
      for (final u in _menuCandidatesFromHtml(res.text)) {
        raw.add({'url': u});
      }
    } on JwxtException catch (e) {
      if (e.code == 'SESSION_EXPIRED') rethrow;
      // 菜单拿不到就用候选路径
    } catch (_) {
      // 菜单拿不到就用候选路径
    }
  }

  final discovered = <String>[];
  for (final item in raw) {
    final value = item['url'];
    if (value == null || value.isEmpty) continue;
    Uri? uri;
    try {
      uri = Uri.parse(value);
    } catch (_) {
      continue;
    }
    final path = uri.hasScheme ? uri.path : value;
    if (!path.startsWith('/jwglxt/')) continue;
    discovered.add(_withCalendarQuery(path, uri.hasScheme ? uri.query : null));
  }

  // 菜单接口明确返回了完整菜单、但没有“校历”入口：说明学校未向该角色开放，
  // 不再请求一批必然 404 的猜测路径。
  if (menuLoaded && discovered.isEmpty) return const [];

  final all = <String>{...discovered, ...calendarCandidates};
  return all.toList();
}

String _withCalendarQuery(String path, String? query) {
  final uri = Uri.parse(path);
  final params = <String, String>{...uri.queryParameters};
  if (!params.containsKey('gnmkdm')) params['gnmkdm'] = 'N2151';
  params.putIfAbsent('layout', () => 'default');
  return uri.replace(queryParameters: params).toString();
}

const officialCalendarIndex = 'https://jiaowu.yitsd.edu.cn/zlxz/xl.htm';

Future<CalendarData> fetchCalendar(
  JwxtClient client, {
  String? termStart,
  String? semesterLabel,
}) async {
  final paths = await discoverCalendarPaths(client);
  final tried = <String>[];

  for (final path in paths) {
    JwxtResponse res;
    try {
      res = await client.get(
        path,
        referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
      );
    } catch (e) {
      tried.add('$path -> $e');
      continue;
    }
    _ensureSession(client, res);
    if (res.statusCode != 200) {
      tried.add('$path -> HTTP ${res.statusCode}');
      continue;
    }

    final contentType = res.contentType ?? '';
    if (contentType.startsWith('image/')) {
      return CalendarData(
        kind: CalendarKind.image,
        title: '校历',
        remoteUrl: res.uri.toString(),
        imageBytes: res.bytes,
      );
    }

    final disposition = res.contentDisposition;
    if (RegExp(
      r'attachment|\.(pdf|xls|xlsx|doc|docx)$',
      caseSensitive: false,
    ).hasMatch(disposition)) {
      return CalendarData(
        kind: CalendarKind.file,
        title: '校历文件',
        remoteUrl: res.uri.toString(),
        filename: filenameOf(disposition, res.uri.toString()),
      );
    }

    if (!RegExp(r'html|json').hasMatch(contentType) &&
        res.bytes.length > 1000) {
      return CalendarData(
        kind: CalendarKind.file,
        title: '校历文件',
        remoteUrl: res.uri.toString(),
        filename: filenameOf(disposition, res.uri.toString()),
      );
    }

    final html = res.text;
    if (!RegExp(
      r'<html|<!doctype',
      caseSensitive: false,
    ).hasMatch(html.substring(0, html.length > 500 ? 500 : html.length))) {
      tried.add('$path -> 非 HTML 内容');
      continue;
    }

    final parsedPage = parseCalendarPage(html, res.uri.toString());
    if (parsedPage == null) {
      tried.add('$path -> 页面中未找到校历内容');
      continue;
    }
    var parsed = parsedPage;

    if (parsed.kind == CalendarKind.image &&
        parsed.imageBytes == null &&
        parsed.remoteUrl.isNotEmpty) {
      try {
        final img = await client.get(parsed.remoteUrl);
        if (img.statusCode == 200) {
          parsed = parsed.copyWith(
            imageBytes: img.bytes,
            remoteUrl: img.uri.toString(),
          );
        }
      } catch (_) {
        // 图片拉不到时仍返回地址，界面可提示
      }
    }

    final term = detectTermStart(parsed) ?? '';
    return parsed.copyWith(termStartDate: term);
  }

  // 教务系统学生菜单没有“校历”，改从教务处公开发布的学年校历生成教学周历。
  final official = await _officialCalendar(
    termStart: termStart,
    semesterLabel: semesterLabel,
  );
  if (official != null) return official;

  throw JwxtException(
    'CALENDAR_NOT_FOUND',
    '教务系统未向学生账号开放“校历”菜单，教务处校历页也未能读取。'
        '可在“设置”里手动填写开学第一周日期，课表周次仍可正常显示。'
        '${tried.isNotEmpty ? '（${tried.take(2).join('；')}）' : ''}',
  );
}

Future<CalendarData?> _officialCalendar({
  String? termStart,
  String? semesterLabel,
}) async {
  final info = _academicInfo(semesterLabel);
  if (info == null) return null;

  final year = info[0];
  final term = info[1];
  final startText = termStart != null && parseDate(termStart) != null
      ? termStart
      : _termStartFor(year, term);
  if (startText == null || parseDate(startText) == null) return null;

  var sourceUrl = officialCalendarIndex;
  final publicClient = JwxtClient(baseUrl: 'https://jiaowu.yitsd.edu.cn');
  try {
    final res = await publicClient.get(
      '/zlxz/xl.htm',
      referer: 'https://jiaowu.yitsd.edu.cn/',
    );
    if (res.statusCode == 200) {
      final doc = html_parser.parse(res.text);
      final target = '$year-${year + 1}';
      for (final a in doc.querySelectorAll('a[href]')) {
        final text = a.text.trim();
        final href = a.attributes['href'] ?? '';
        if (href.isEmpty || !text.contains('校历') || !text.contains(target)) {
          continue;
        }
        final link = Uri.tryParse(href);
        if (link == null) continue;
        sourceUrl = (link.hasScheme ? link : res.uri.resolveUri(link))
            .toString();
        break;
      }
    }
  } catch (_) {
    // 教务处页面打不开时，仍用内置的开学日期生成周历
  } finally {
    publicClient.close();
  }

  return _buildTermCalendar(
    year: year,
    term: term,
    startText: startText,
    sourceUrl: sourceUrl,
  );
}

List<int>? _academicInfo(String? label) {
  if (label != null && label.isNotEmpty) {
    final m = RegExp(r'(\d{4})-(\d{4}).*?第?\s*([123一二三])\s*学期')
        .firstMatch(label);
    if (m != null) {
      final year = int.tryParse(m.group(1)!);
      final termText = m.group(3)!;
      final term =
          int.tryParse(termText) ?? const {'一': 1, '二': 2, '三': 3}[termText];
      if (year != null && term != null) return [year, term];
    }
  }

  final now = DateTime.now();
  if (now.month >= 8) return [now.year, 1];
  if (now.month <= 1) return [now.year - 1, 1];
  return [now.year - 1, 2];
}

String? _termStartFor(int year, int term) {
  const starts = {
    '2026-1': '2026-08-31',
    '2026-2': '2027-03-09',
    '2025-1': '2025-09-01',
    '2025-2': '2026-02-23',
    '2024-1': '2024-08-26',
    '2024-2': '2025-02-24',
  };
  return starts['$year-$term'];
}

CalendarData _buildTermCalendar({
  required int year,
  required int term,
  required String startText,
  String sourceUrl = '',
}) {
  final start = parseDate(startText)!;
  final weeks = _teachingWeeks(year, term);
  final vacationStart = year == 2026 && term == 1
      ? DateTime(2027, 1, 26)
      : dateOfWeek(start, weeks + 1, 1);
  final holidays = _holidaysFor(year, term);
  final holidayDates = <String>{};
  for (final holiday in holidays) {
    var day = DateTime(holiday.start.year, holiday.start.month, holiday.start.day);
    final end = DateTime(holiday.end.year, holiday.end.month, holiday.end.day);
    while (!day.isAfter(end)) {
      holidayDates.add(formatMd(day));
      day = day.add(const Duration(days: 1));
    }
  }

  final rows = <List<String>>[];
  for (var w = 1; w <= weeks; w++) {
    final monday = start.add(Duration(days: (w - 1) * 7));
    final sunday = monday.add(const Duration(days: 6));
    final days = [
      for (var d = 0; d < 7; d++) formatMd(monday.add(Duration(days: d))),
    ];
    final notes = <String>[];
    if (w == 1) notes.add('开学');
    for (final holiday in holidays) {
      if (!holiday.end.isBefore(monday) && !holiday.start.isAfter(sunday)) {
        notes.add(holiday.name);
      }
    }
    if (w == weeks) {
      notes.add(
        term == 1
            ? '寒假 ${formatDate(vacationStart)} 起'
            : '暑假 ${formatDate(vacationStart)} 起',
      );
    }
    rows.add(['第$w周', ...days, notes.join('；')]);
  }

  final termName = term == 1 ? '第一' : '第二';
  return CalendarData(
    kind: CalendarKind.table,
    title: '$year-${year + 1}学年$termName学期教学周历',
    columns: const ['周次', '周一', '周二', '周三', '周四', '周五', '周六', '周日', '备注'],
    rows: rows,
    termStartDate: startText,
    holidayDates: holidayDates,
    remoteUrl: sourceUrl,
  );
}

int _teachingWeeks(int year, int term) {
  // 2026-2027 第一学期教务处安排 21 周，其余学期按 20 周教学周生成。
  return year == 2026 && term == 1 ? 21 : 20;
}

class _CalendarHoliday {
  const _CalendarHoliday(this.name, this.start, this.end);

  final String name;
  final DateTime start;
  final DateTime end;
}

List<_CalendarHoliday> _holidaysFor(int year, int term) {
  if (year == 2024 && term == 1) {
    return [
      _CalendarHoliday('中秋节假期', DateTime(2024, 9, 15), DateTime(2024, 9, 17)),
      _CalendarHoliday('国庆节假期', DateTime(2024, 10, 1), DateTime(2024, 10, 7)),
      _CalendarHoliday('元旦假期', DateTime(2025, 1, 1), DateTime(2025, 1, 1)),
    ];
  }
  if (year == 2024 && term == 2) {
    return [
      _CalendarHoliday('清明节假期', DateTime(2025, 4, 4), DateTime(2025, 4, 6)),
      _CalendarHoliday('劳动节假期', DateTime(2025, 5, 1), DateTime(2025, 5, 5)),
      _CalendarHoliday('端午节假期', DateTime(2025, 5, 31), DateTime(2025, 6, 2)),
    ];
  }
  if (year == 2025 && term == 1) {
    return [
      _CalendarHoliday('国庆/中秋假期', DateTime(2025, 10, 1), DateTime(2025, 10, 8)),
      _CalendarHoliday('元旦假期', DateTime(2026, 1, 1), DateTime(2026, 1, 1)),
    ];
  }
  if (year == 2025 && term == 2) {
    return [
      _CalendarHoliday('清明节假期', DateTime(2026, 4, 4), DateTime(2026, 4, 6)),
      _CalendarHoliday('劳动节假期', DateTime(2026, 5, 1), DateTime(2026, 5, 5)),
      _CalendarHoliday('端午节假期', DateTime(2026, 6, 19), DateTime(2026, 6, 21)),
    ];
  }
  if (year == 2026 && term == 1) {
    return [
      _CalendarHoliday('中秋节假期', DateTime(2026, 9, 25), DateTime(2026, 9, 27)),
      _CalendarHoliday('国庆节假期', DateTime(2026, 10, 1), DateTime(2026, 10, 7)),
      _CalendarHoliday('元旦假期', DateTime(2027, 1, 1), DateTime(2027, 1, 1)),
    ];
  }
  if (year == 2026 && term == 2) {
    return [
      _CalendarHoliday('清明节假期', DateTime(2027, 4, 3), DateTime(2027, 4, 5)),
      _CalendarHoliday('劳动节假期', DateTime(2027, 5, 1), DateTime(2027, 5, 5)),
      _CalendarHoliday('端午节假期', DateTime(2027, 6, 9), DateTime(2027, 6, 9)),
    ];
  }
  return const [];
}

const gradePagePath =
    '/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default';

const gradeQueryPath =
    '/jwglxt/cjcx/cjcx_cxXsgrcj.html?doType=query&gnmkdm=N305005';

const academicStatusPath =
    '/jwglxt/xsxy/xsxyqk_cxXsxyqkIndex.html?gnmkdm=N105515&layout=default';

/// 从「学生学业情况查询」读取培养方案的毕业学分要求。
///
/// 页面是约 300 KB 的 HTML，培养方案树以脚本模板形式内嵌，
/// 解析逻辑见 [parseGraduationRequirement]。
Future<GraduationRequirement> loadGraduationRequirement(
  JwxtClient client,
) async {
  final page = await client.get(
    academicStatusPath,
    referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
  );
  _ensureSession(client, page);
  final text = page.text;
  if (page.statusCode != 200 || text.contains('用户登录')) {
    throw JwxtException('PLAN_PAGE', '学业情况页面无法访问（HTTP ${page.statusCode}），教务系统可能已改版');
  }
  final requirement = parseGraduationRequirement(text);
  if (requirement == null) {
    throw JwxtException('PLAN_PARSE', '未能从教务学业情况页读取到培养方案总学分');
  }
  return requirement;
}

/// 加载学生全部成绩。
///
/// V-9.0 的成绩页脚本通过 `cjcx_cxXsgrcj.html?doType=query` 取 jqGrid 数据；
/// 分页参数不是 `page/rows`，而是 `queryModel.currentPage` / `queryModel.showCount`。
/// 这里一次取 100 条，若记录更多则按页续取，最多 20 页，避免漏成绩。
Future<GradeData> loadGrades(JwxtClient client) async {
  final page = await client.get(
    gradePagePath,
    referer: client.absolute('/jwglxt/xtgl/index_initMenu.html').toString(),
  );
  _ensureSession(client, page);
  if (page.statusCode != 200 || !page.text.contains('cjcx')) {
    throw JwxtException(
      'GRADE_PAGE',
      '成绩页面无法访问（HTTP ${page.statusCode}），教务系统可能已改版',
    );
  }

  final records = <GradeRecord>[];
  var totalCount = 0;
  var capped = false;

  for (var pageNo = 1; pageNo <= 20; pageNo++) {
    final res = await _postGradeQuery(client, page.uri.toString(), pageNo);
    _ensureSession(client, res);
    if (res.statusCode != 200) {
      throw JwxtException('GRADE_FETCH', '成绩接口返回 HTTP ${res.statusCode}，请稍后重试');
    }

    var parsed = parseGradesJson(res.text);
    if (parsed == null) {
      // 部分教务版本对 showCount 或排序参数敏感，回退到旧版参数再试一次。
      final fallback = await _postGradeQuery(
        client,
        page.uri.toString(),
        pageNo,
        showCount: 20,
        extended: false,
      );
      _ensureSession(client, fallback);
      if (fallback.statusCode == 200) parsed = parseGradesJson(fallback.text);
      if (parsed == null) {
        throw JwxtException(
          'GRADE_PARSE',
          '成绩接口返回的不是有效数据（HTTP ${res.statusCode}，'
          '${res.contentType ?? '未知类型'}）：${_responseSnippet(res.text)}',
        );
      }
    }

    totalCount = parsed.totalCount;
    records.addAll(parsed.records);

    if (parsed.records.isEmpty ||
        totalCount == 0 ||
        records.length >= totalCount) {
      break;
    }
    if (pageNo == 20) capped = true;
  }

  final seen = <String>{};
  final unique = <GradeRecord>[];
  for (final record in records) {
    if (seen.add(record.key)) unique.add(record);
  }

  return GradeData(
    records: unique,
    totalCount: totalCount < unique.length ? unique.length : totalCount,
    fetchedAt: DateTime.now(),
    warning: capped || unique.length < totalCount
        ? '成绩记录较多，已加载 ${unique.length} / $totalCount 条'
        : '',
  );
}

Future<JwxtResponse> _postGradeQuery(
  JwxtClient client,
  String referer,
  int pageNo, {
  int showCount = 100,
  bool extended = true,
}) {
  final now = DateTime.now().millisecondsSinceEpoch.toString();
  return client.postForm(
    gradeQueryPath,
    {
      'xnm': '',
      'xqm': '',
      'sfzgcj': '',
      'cxbkjgcj': '',
      'kcbj': '',
      'pkey': '',
      'zd_fzdm': 'N305005-xs',
      if (extended) '_search': 'false',
      if (extended) 'nd': now,
      'queryModel.currentPage': '$pageNo',
      'queryModel.showCount': '$showCount',
      if (extended) 'queryModel.sortName': '',
      if (extended) 'queryModel.sortOrder': 'asc',
      if (extended) 'time': now,
    },
    referer: referer,
    headers: {
      'X-Requested-With': 'XMLHttpRequest',
      'Accept': 'application/json, text/javascript, */*; q=0.01',
    },
  );
}

String _responseSnippet(String text) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.isEmpty) return '空响应';
  return flat.length > 60 ? '${flat.substring(0, 60)}…' : flat;
}
