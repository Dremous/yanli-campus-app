import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../core/term.dart';
import '../models/models.dart';

class ParsedSchedule {
  const ParsedSchedule({
    required this.sections,
    required this.days,
    required this.courses,
    required this.empty,
    required this.warning,
    this.studentName = '',
    this.studentId = '',
    this.studentProfile,
  });

  final List<Section> sections;
  final List<DayInfo> days;
  final List<Course> courses;
  final bool empty;
  final String warning;
  final String studentName;
  final String studentId;
  final Profile? studentProfile;
}

const _dayChars = {
  '一': 1,
  '二': 2,
  '三': 3,
  '四': 4,
  '五': 5,
  '六': 6,
  '日': 7,
  '天': 7,
};

final _weekRe = RegExp(
  r'(\d{1,2}(?:\s*[-–~]\s*\d{1,2})?(?:\s*[,，、]\s*\d{1,2}(?:\s*[-–~]\s*\d{1,2})?)*)\s*周',
);
final _sectionRe = RegExp(r'第?\s*(\d{1,2})\s*(?:[,，\-–~]\s*(\d{1,2}))?\s*节');
final _roomRe = RegExp(r'(楼|室|校区|教室|机房|体育馆|实验|报告厅|号|中心|[A-Za-z]{1,3}\d{2,})');
final _timeRe = RegExp(r'(\d{1,2}:\d{2})\s*[-–~至]\s*(\d{1,2}:\d{2})');

Profile _studentProfileFromJson(
  Object? xsxx, {
  required String studentName,
  required String studentId,
}) {
  final map = xsxx is Map ? xsxx : const {};
  String pick(List<String> keys) {
    for (final key in keys) {
      final value = '${map[key] ?? ''}'.trim();
      if (value.isNotEmpty && value != 'null') return value;
    }
    return '';
  }

  return Profile(
    xh: studentId.isNotEmpty ? studentId : pick(['XH', 'xh']),
    xm: studentName.isNotEmpty ? studentName : pick(['XM', 'xm']),
    gender: pick(['XB', 'xb', 'XBDM', 'xbdm']),
    college: pick(['YXMC', 'yxmc', 'YX', 'yx']),
    major: pick(['ZYMC', 'zymc', 'ZY', 'zy']),
    className: pick(['BJM', 'bjm', 'BH', 'bh']),
    gradeYear: pick(['NJ', 'nj', 'NJDM', 'njdm']),
    enrollmentDate: pick(['RXRQ', 'rxrq', 'RXNY', 'rxny']),
    studentStatus: pick(['XJZT', 'xjzt', 'XJZTMC', 'xjztmc']),
  );
}

List<Semester> parseSemesters(Document doc, {DateTime? now}) {
  final select =
      doc.querySelector('select#xnxqh') ??
      doc.querySelector('select[name="xnxqh"]');
  if (select == null) return const [];
  final out = <Semester>[];
  for (final option in select.querySelectorAll('option')) {
    final value = (option.attributes['value'] ?? '').trim();
    final label = option.text.trim();
    if (value.isEmpty || label.isEmpty) continue;
    final semester = Semester(
      value: value,
      label: label,
      selected: option.attributes.containsKey('selected'),
    );
    if (semester.isThirdTerm) continue;
    out.add(semester);
  }
  final current = currentAcademicSemester(now ?? DateTime.now());
  out.removeWhere((s) => s.isAfter(current));
  return out;
}

/// 正方 V-9.0 的课表首页把学年、学期拆成两个下拉框（#xnm / #xqm）。
/// 这里合并为客户端统一使用的 Semester 列表，value 形如 `2026|3`。
List<Semester> parseSemestersV9(Document doc, {DateTime? now}) {
  final yearSelect = doc.querySelector('select#xnm');
  final termSelect = doc.querySelector('select#xqm');
  if (yearSelect == null || termSelect == null) return const [];

  final years = <String, String>{};
  for (final option in yearSelect.querySelectorAll('option')) {
    final value = (option.attributes['value'] ?? '').trim();
    final label = option.text.trim();
    if (RegExp(r'^\d{4}$').hasMatch(value)) years[value] = label;
  }
  final terms = <String, String>{};
  for (final option in termSelect.querySelectorAll('option')) {
    final value = (option.attributes['value'] ?? '').trim();
    final label = option.text.trim();
    if (value.isNotEmpty && label.isNotEmpty) terms[value] = label;
  }
  if (years.isEmpty || terms.isEmpty) return const [];

  String selectedOf(Element select, Map<String, String> values) {
    for (final option in select.querySelectorAll('option')) {
      if (!option.attributes.containsKey('selected')) continue;
      final value = (option.attributes['value'] ?? '').trim();
      if (values.containsKey(value)) return value;
    }
    return values.keys.first;
  }

  final selectedYear = selectedOf(yearSelect, years);
  final selectedTerm = selectedOf(termSelect, terms);
  final yearList = years.keys.map(int.tryParse).whereType<int>().toList()
    ..sort((a, b) => b.compareTo(a));

  final out = <Semester>[];
  for (final year in yearList) {
    for (final entry in terms.entries) {
      final semester = Semester(
        value: '$year|${entry.key}',
        label: '$year-${year + 1} 第${entry.value}学期',
        selected: '$year' == selectedYear && entry.key == selectedTerm,
      );
      if (semester.isThirdTerm) continue;
      out.add(semester);
    }
  }
  final current = currentAcademicSemester(now ?? DateTime.now());
  out.removeWhere((s) => s.isAfter(current));
  return out;
}

Element? _closestTable(Element el) {
  Node? p = el.parent;
  while (p != null) {
    if (p is Element && p.localName == 'table') return p;
    p = p.parent;
  }
  return null;
}

Element? _pickKbTable(Document doc) {
  for (final sel in [
    '#kbtable',
    '#kbgrid_table_0',
    'table.kbtable',
    'table#kb',
  ]) {
    final el = doc.querySelector(sel);
    if (el != null) return el;
  }

  Element? best;
  var bestScore = 0;
  for (final table in doc.querySelectorAll('table')) {
    if (_closestTable(table) != null) continue;
    var days = 0;
    for (final cell in table.querySelectorAll('th,td')) {
      if (RegExp(r'^(星期|周)[一二三四五六日天]$').hasMatch(cell.text.trim())) days++;
    }
    final score = days * 100 + table.querySelectorAll('td').length;
    if (score > bestScore) {
      bestScore = score;
      best = table;
    }
  }
  return bestScore >= 500 ? best : null;
}

String _cellTextWithLines(Element cell) {
  final sb = StringBuffer();

  void walk(Node node) {
    if (node is Text) {
      sb.write(node.text);
      return;
    }
    if (node is! Element) return;
    if (node.localName == 'br') {
      sb.write('\n');
      return;
    }
    for (final child in node.nodes) {
      walk(child);
    }
    if (const {'div', 'p', 'li', 'tr'}.contains(node.localName)) sb.write('\n');
  }

  walk(cell);
  return sb.toString();
}

List<String> _cellLines(Element cell) {
  final text = _cellTextWithLines(cell)
      .replaceAll('\u00a0', ' ')
      .replaceAll('\r', '');
  return text
      .split('\n')
      .map((s) => s.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .map((s) => s.replaceFirst(RegExp(r'^[◆◇*·\-–—\s]+'), '').trim())
      .where((s) => s.isNotEmpty && !RegExp(r'^[◆◇*·\-–—]+$').hasMatch(s))
      .toList();
}

class _Origin {
  _Origin(this.cell, this.row, this.col, this.rowspan, this.colspan);

  final Element cell;
  final int row;
  final int col;
  final int rowspan;
  final int colspan;
}

class _Cell {
  _Cell(this.origin, this.isOrigin);

  final _Origin origin;
  final bool isOrigin;
}

class _Grid {
  _Grid(this.cells, this.origins, this.rowCount);

  final List<List<_Cell?>> cells;
  final List<_Origin> origins;
  final int rowCount;
}

_Grid _buildGrid(Element table) {
  final trs = table
      .querySelectorAll('tr')
      .where((tr) => _closestTable(tr) == table)
      .toList();
  final grid = <List<_Cell?>>[];
  final origins = <_Origin>[];

  for (var r = 0; r < trs.length; r++) {
    while (grid.length <= r) {
      grid.add(<_Cell?>[]);
    }
    final cells = trs[r].children
        .where((e) => e.localName == 'td' || e.localName == 'th')
        .toList();
    var c = 0;
    for (final cell in cells) {
      while (c < grid[r].length && grid[r][c] != null) {
        c++;
      }
      final colspan = int.tryParse(cell.attributes['colspan'] ?? '1') ?? 1;
      final rowspan = int.tryParse(cell.attributes['rowspan'] ?? '1') ?? 1;
      final origin = _Origin(
        cell,
        r,
        c,
        rowspan < 1 ? 1 : rowspan,
        colspan < 1 ? 1 : colspan,
      );
      for (var dr = 0; dr < origin.rowspan; dr++) {
        final row = r + dr;
        while (grid.length <= row) {
          grid.add(<_Cell?>[]);
        }
        for (var dc = 0; dc < origin.colspan; dc++) {
          final col = c + dc;
          while (grid[row].length <= col) {
            grid[row].add(null);
          }
          grid[row][col] = _Cell(origin, dr == 0 && dc == 0);
        }
      }
      origins.add(origin);
      c += origin.colspan;
    }
  }

  return _Grid(grid, origins, trs.length);
}

List<DayInfo> _buildDays() => const [
  DayInfo(index: 1, label: '周一', short: '一'),
  DayInfo(index: 2, label: '周二', short: '二'),
  DayInfo(index: 3, label: '周三', short: '三'),
  DayInfo(index: 4, label: '周四', short: '四'),
  DayInfo(index: 5, label: '周五', short: '五'),
  DayInfo(index: 6, label: '周六', short: '六'),
  DayInfo(index: 7, label: '周日', short: '日'),
];

List<int>? expandWeeks(String text) {
  final matches = _weekRe.allMatches(text).toList();
  if (matches.isEmpty) return null;
  final set = <int>{};
  for (final m in matches) {
    final body = m.group(1)!;
    for (final part in body.split(RegExp(r'[,，、]'))) {
      final nums = part
          .split(RegExp(r'[-–~]'))
          .map((x) => int.tryParse(x.trim()))
          .whereType<int>()
          .toList();
      if (nums.isEmpty) continue;
      final from = nums.first;
      final to = nums.length > 1 ? nums[1] : nums.first;
      if (to < from) {
        set.add(from);
        continue;
      }
      for (var w = from; w <= to && w <= 30; w++) {
        set.add(w);
      }
    }
  }
  final list = set.toList()..sort();
  final evenOnly = text.contains('双') && !text.contains('单');
  final oddOnly = text.contains('单') && !text.contains('双');
  if (evenOnly) list.removeWhere((w) => w.isOdd);
  if (oddOnly) list.removeWhere((w) => w.isEven);
  return list.isEmpty ? null : list;
}

class _CourseLine {
  _CourseLine({
    required this.name,
    required this.teacher,
    required this.room,
    required this.weekText,
    required this.sectionText,
    required this.weeks,
    required this.raw,
  });

  final String name;
  final String teacher;
  final String room;
  final String weekText;
  final String sectionText;
  final List<int>? weeks;
  final String raw;
}

_CourseLine? _parseCourseLines(List<String> lines, {List<int>? weeks}) {
  if (lines.isEmpty) return null;
  final name = lines.first.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (name.isEmpty || RegExp(r'^(备注|说明)[：:]?$').hasMatch(name)) return null;

  var weekText = '';
  var sectionText = '';
  var room = '';
  var teacher = '';
  final leftovers = <String>[];

  for (final raw in lines.skip(1)) {
    var line = raw.trim();
    if (line.isEmpty) continue;

    if (weekText.isEmpty &&
        line.contains('周') &&
        !RegExp(r'^(星期|周)[一二三四五六日天]').hasMatch(line)) {
      final m = _weekRe.firstMatch(line);
      if (m != null) {
        weekText = m.group(0)!;
        line = line.replaceFirst(m.group(0)!, '').trim();
        if (line.isEmpty) continue;
      }
    }
    if (sectionText.isEmpty &&
        line.contains('节') &&
        !RegExp(r'^(星期|周)[一二三四五六日天]').hasMatch(line)) {
      final m = _sectionRe.firstMatch(line);
      if (m != null) {
        sectionText = m.group(0)!;
        line = line.replaceFirst(m.group(0)!, '').trim();
        if (line.isEmpty) continue;
      }
    }
    if (room.isEmpty &&
        _roomRe.hasMatch(line) &&
        !RegExp(r'^[\u4e00-\u9fa5·]{2,4}$').hasMatch(line)) {
      room = line;
      continue;
    }
    leftovers.add(line);
  }

  if (teacher.isEmpty && leftovers.isNotEmpty) {
    final nameLike = leftovers
        .where(
          (l) =>
              RegExp(r'^[\u4e00-\u9fa5·]{2,8}([，,、][\u4e00-\u9fa5·]{2,8})*$')
                  .hasMatch(l),
        )
        .toList();
    if (nameLike.isNotEmpty) {
      teacher = nameLike.last;
    } else {
      teacher = leftovers.where((l) => !_roomRe.hasMatch(l)).isNotEmpty
          ? leftovers.where((l) => !_roomRe.hasMatch(l)).last
          : '';
    }
  }
  if (room.isEmpty && leftovers.isNotEmpty && teacher.isNotEmpty) {
    final idx = leftovers.lastIndexOf(teacher);
    if (idx > 0) room = leftovers[idx - 1];
  }
  if (teacher.isEmpty && room.isEmpty && leftovers.isNotEmpty) {
    teacher = leftovers.join(' ');
  }

  return _CourseLine(
    name: name,
    teacher: teacher.trim(),
    room: room.trim(),
    weekText: weekText,
    sectionText: sectionText,
    weeks: expandWeeks(weekText) ?? weeks,
    raw: lines.join('\n'),
  );
}

int _colorOf(String name) {
  var hash = 0;
  for (final code in name.codeUnits) {
    hash = (hash * 31 + code) % 100000;
  }
  return hash % 8;
}

/// 正方 V-9.0 个人课表：POST `/kbcx/xskbcx_cxXsgrkb.html` 返回 JSON。
/// 返回 null 表示不是可识别的课表 JSON；空课表是合法结果。
ParsedSchedule? parseScheduleJson(String text, {int minSections = 12}) {
  dynamic root;
  try {
    root = jsonDecode(text);
  } catch (_) {
    return null;
  }
  if (root is! Map) return null;
  final rawCourses = root['kbList'];
  if (rawCourses is! List) return null;

  final xsxx = root['xsxx'];
  final studentName = xsxx is Map ? '${xsxx['XM'] ?? ''}'.trim() : '';
  final studentId = xsxx is Map ? '${xsxx['XH'] ?? ''}'.trim() : '';

  final courses = <Course>[];
  var maxSection = minSections;
  for (final raw in rawCourses) {
    if (raw is! Map) continue;
    final name = '${raw['kcmc'] ?? ''}'.trim();
    if (name.isEmpty) continue;

    final dayText = '${raw['xqjmc'] ?? ''}';
    final dayMatch = RegExp(r'(?:星期|周)([一二三四五六日天])').firstMatch(dayText);
    final day =
        int.tryParse('${raw['xqj'] ?? ''}') ??
        (dayMatch == null ? null : _dayChars[dayMatch.group(1)!]);
    if (day == null || day < 1 || day > 7) continue;

    final sectionText = '${raw['jcor'] ?? raw['jc'] ?? ''}';
    final range = RegExp(r'(\d{1,2})\s*[-–~至]\s*(\d{1,2})')
        .firstMatch(sectionText);
    final single = RegExp(r'(\d{1,2})').firstMatch(sectionText);
    final start = range != null
        ? int.tryParse(range.group(1)!)
        : int.tryParse(single?.group(1) ?? '');
    final end = range != null ? int.tryParse(range.group(2)!) : start;
    if (start == null || end == null || start < 1 || end < start) continue;
    if (start > 20 || end > 20) continue;

    final weekText = '${raw['zcd'] ?? ''}'.trim();
    final weeks = expandWeeks(weekText) ?? const <int>[];
    final teacher = '${raw['xm'] ?? ''}'.trim();
    final room = '${raw['cdmc'] ?? ''}'.trim();

    courses.add(
      Course(
        id: '',
        name: name,
        teacher: teacher,
        room: room,
        day: day,
        startSection: start,
        endSection: end,
        span: end - start + 1,
        weekText: weekText,
        weeks: weeks,
        raw: '$name\n$weekText\n$sectionText\n$room\n$teacher',
        color: 0,
      ),
    );
    if (end > maxSection) maxSection = end;
  }

  final merged = <Course>[];
  final index = <String, int>{};
  for (final course in courses) {
    final key = [
      course.name,
      course.day,
      course.startSection,
      course.endSection,
      course.room,
      course.teacher,
    ].join('|');
    if (index.containsKey(key)) {
      final i = index[key]!;
      final exist = merged[i];
      final weeks = ({...exist.weeks, ...course.weeks}.toList()..sort());
      final weekText = exist.weekText == course.weekText
          ? exist.weekText
          : [
              exist.weekText,
              course.weekText,
            ].where((s) => s.isNotEmpty).join('，');
      merged[i] = Course(
        id: exist.id,
        name: exist.name,
        teacher: exist.teacher,
        room: exist.room,
        day: exist.day,
        startSection: exist.startSection,
        endSection: exist.endSection,
        span: exist.span,
        weekText: weekText,
        weeks: weeks,
        raw: '${exist.raw}\n${course.raw}',
        color: exist.color,
      );
      continue;
    }
    index[key] = merged.length;
    merged.add(
      Course(
        id: 'c${merged.length + 1}',
        name: course.name,
        teacher: course.teacher,
        room: course.room,
        day: course.day,
        startSection: course.startSection,
        endSection: course.endSection,
        span: course.span,
        weekText: course.weekText,
        weeks: course.weeks,
        raw: course.raw,
        color: _colorOf(course.name),
      ),
    );
  }

  return ParsedSchedule(
    sections: [
      for (var i = 1; i <= maxSection; i++) Section(index: i, label: '第$i节'),
    ],
    days: _buildDays(),
    courses: merged,
    empty: merged.isEmpty,
    warning: merged.isEmpty ? '课表接口返回成功，但本学期没有排课记录' : '',
    studentName: studentName,
    studentId: studentId,
    studentProfile: _studentProfileFromJson(
      xsxx,
      studentName: studentName,
      studentId: studentId,
    ),
  );
}

ParsedSchedule parseSchedule(String html) {
  final doc = html_parser.parse(html);
  final table = _pickKbTable(doc);
  if (table == null) {
    return ParsedSchedule(
      sections: const [],
      days: _buildDays(),
      courses: const [],
      empty: true,
      warning: '未识别到课表表格（kbtable）',
    );
  }

  final parsedGrid = _buildGrid(table);
  final grid = parsedGrid.cells;

  var headerRow = -1;
  final dayCols = <int, int>{};
  for (var r = 0; r < parsedGrid.rowCount && r < 4; r++) {
    final found = <int, int>{};
    final row = grid[r];
    for (var c = 0; c < row.length; c++) {
      final cell = row[c];
      if (cell == null || !cell.isOrigin) continue;
      final text = cell.origin.cell.text.replaceAll(RegExp(r'\s+'), '').trim();
      final m = RegExp(r'^(?:星期|周)([一二三四五六日天])$').firstMatch(text);
      if (m != null) found[c] = _dayChars[m.group(1)]!;
    }
    if (found.length >= 5) {
      headerRow = r;
      dayCols.addAll(found);
      break;
    }
  }

  if (dayCols.isEmpty) {
    final maxCols = grid.fold<int>(
      0,
      (m, row) => row.length > m ? row.length : m,
    );
    final dayStart = maxCols - 7 < 1 ? 1 : maxCols - 7;
    for (var c = dayStart; c < maxCols; c++) {
      dayCols[c] = c - dayStart + 1;
    }
  }

  final firstDayCol = dayCols.keys.reduce((a, b) => a < b ? a : b);
  final sectionCol = firstDayCol - 1 < 0 ? 0 : firstDayCol - 1;
  final dataStart = headerRow >= 0 ? headerRow + 1 : 0;

  final sections = <Section>[];
  for (var r = dataStart; r < parsedGrid.rowCount; r++) {
    final row = r < grid.length ? grid[r] : <_Cell?>[];
    if (sectionCol >= row.length) continue;
    final cell = row[sectionCol];
    final lines = cell == null ? <String>[] : _cellLines(cell.origin.cell);
    final label = lines.firstWhere(
      (l) => l.contains('节'),
      orElse: () => lines.isNotEmpty ? lines.first : '第${sections.length + 1}节',
    );
    final timeLine = lines.firstWhere(
      (l) => _timeRe.hasMatch(l),
      orElse: () => '',
    );
    final tm = _timeRe.firstMatch(timeLine);
    sections.add(
      Section(
        index: sections.length + 1,
        label: label,
        start: tm?.group(1) ?? '',
        end: tm?.group(2) ?? '',
      ),
    );
  }

  final courses = <Course>[];
  for (final origin in parsedGrid.origins) {
    if (origin.row < dataStart) continue;
    final day = dayCols[origin.col];
    if (day == null) continue;

    final blocks = origin.cell
        .querySelectorAll(
          'div.kbcontent1, div.kbcontent, div.kbitem, div.kb-cell-content',
        )
        .toList();
    final blockLines = <List<String>>[];
    if (blocks.isNotEmpty) {
      blockLines.addAll(blocks.map(_cellLines));
    } else {
      final divs = origin.cell.children
          .where((e) => e.localName == 'div' && e.text.trim().isNotEmpty)
          .toList();
      if (divs.length > 1) {
        blockLines.addAll(divs.map(_cellLines));
      } else {
        blockLines.add(_cellLines(origin.cell));
      }
    }

    for (final lines in blockLines) {
      final parsed = _parseCourseLines(lines);
      if (parsed == null) continue;
      if (RegExp(r'^(时间|节次|星期)[一二三四五六日天]?$').hasMatch(parsed.name)) continue;
      final sectionIndex = origin.row - dataStart + 1;
      courses.add(
        Course(
          id: '',
          name: parsed.name,
          teacher: parsed.teacher,
          room: parsed.room,
          day: day,
          startSection: sectionIndex < 1 ? 1 : sectionIndex,
          endSection: sectionIndex + origin.rowspan - 1,
          span: origin.rowspan,
          weekText: parsed.weekText,
          weeks: parsed.weeks ?? const [],
          raw: parsed.raw,
          color: 0,
        ),
      );
    }
  }

  final merged = <Course>[];
  final index = <String, int>{};
  for (final c in courses) {
    final key = [
      c.name,
      c.day,
      c.startSection,
      c.endSection,
      c.room,
      c.teacher,
    ].join('|');
    if (index.containsKey(key)) {
      final i = index[key]!;
      final exist = merged[i];
      final weeks = ({...exist.weeks, ...c.weeks}.toList()..sort());
      merged[i] = Course(
        id: exist.id,
        name: exist.name,
        teacher: exist.teacher,
        room: exist.room,
        day: exist.day,
        startSection: exist.startSection,
        endSection: exist.endSection,
        span: exist.span,
        weekText: exist.weekText.isEmpty ? c.weekText : exist.weekText,
        weeks: weeks,
        raw: '${exist.raw}\n${c.raw}',
        color: exist.color,
      );
      continue;
    }
    index[key] = merged.length;
    merged.add(
      Course(
        id: 'c${merged.length + 1}',
        name: c.name,
        teacher: c.teacher,
        room: c.room,
        day: c.day,
        startSection: c.startSection,
        endSection: c.endSection,
        span: c.span,
        weekText: c.weekText,
        weeks: c.weeks,
        raw: c.raw,
        color: _colorOf(c.name),
      ),
    );
  }

  return ParsedSchedule(
    sections: sections,
    days: _buildDays(),
    courses: merged,
    empty: merged.isEmpty,
    warning: merged.isEmpty ? '课表查询成功，但没有解析到课程（可能本学期未排课或模板不同）' : '',
  );
}

String _titleOf(Document doc) {
  final node = doc.querySelector('.title, .panel-heading, h1, h2');
  final text = node?.text.trim() ?? '';
  if (text.isNotEmpty) return text;
  final t = doc.querySelector('title')?.text.trim() ?? '';
  return t.contains('校历') ? t : '校历';
}

CalendarData? parseCalendarPage(String html, String pageUrl) {
  final doc = html_parser.parse(html);
  final base = Uri.tryParse(pageUrl);
  final title = _titleOf(doc);
  if (RegExp(
    r'系统维护|404|页面不存在|not\s*found',
    caseSensitive: false,
  ).hasMatch(title)) {
    return null;
  }

  String abs(String src) {
    if (base == null) return src;
    return base.resolve(src).toString();
  }

  final images = <Map<String, dynamic>>[];
  for (final img in doc.querySelectorAll('img')) {
    final src = img.attributes['src'] ?? '';
    if (src.isEmpty ||
        RegExp(
          r'logo|icon|arrow|bg|avatar|404|error|nophoto|placeholder|loading|blank',
          caseSensitive: false,
        ).hasMatch(src)) {
      continue;
    }
    images.add({
      'src': src,
      'w': int.tryParse(img.attributes['width'] ?? '0') ?? 0,
      'h': int.tryParse(img.attributes['height'] ?? '0') ?? 0,
      'alt': img.attributes['alt'] ?? '',
    });
  }
  if (images.isNotEmpty) {
    final preferred = images.firstWhere(
      (i) => RegExp(
        r'xl|calendar|校历',
        caseSensitive: false,
      ).hasMatch('${i['src']}${i['alt']}'),
      orElse: () {
        images.sort(
          (a, b) => ((b['w'] as int) * (b['h'] as int)).compareTo(
            (a['w'] as int) * (a['h'] as int),
          ),
        );
        return images.first;
      },
    );
    return CalendarData(
      kind: CalendarKind.image,
      title: title,
      remoteUrl: abs(preferred['src'] as String),
    );
  }

  final iframe = doc.querySelector('iframe')?.attributes['src'];
  if (iframe != null && iframe.isNotEmpty) {
    return CalendarData(
      kind: CalendarKind.file,
      title: title,
      remoteUrl: abs(iframe),
      filename: '校历',
    );
  }

  for (final a in doc.querySelectorAll('a[href]')) {
    final href = a.attributes['href'] ?? '';
    final text = a.text.trim();
    if (RegExp(
          r'\.(pdf|xls|xlsx|doc|docx|png|jpg|jpeg)$',
          caseSensitive: false,
        ).hasMatch(href) &&
        RegExp(r'校历|周历|教学|进程').hasMatch('$text$href')) {
      return CalendarData(
        kind: CalendarKind.file,
        title: title,
        remoteUrl: abs(href),
        filename: text.isNotEmpty ? text : '校历',
      );
    }
  }

  Element? best;
  var bestScore = 0;
  for (final table in doc.querySelectorAll('table')) {
    if (_closestTable(table) != null) continue;
    final text = table.text;
    if (!RegExp(r'周次|星期|周历|月份|日期').hasMatch(text)) continue;
    final score =
        table.querySelectorAll('tr').length * 10 +
        table.querySelectorAll('td').length;
    if (score > bestScore) {
      bestScore = score;
      best = table;
    }
  }
  if (best != null) {
    final parsed = _parseCalendarTable(best);
    if (parsed != null && parsed.$2.isNotEmpty) {
      return CalendarData(
        kind: CalendarKind.table,
        title: title,
        columns: parsed.$1,
        rows: parsed.$2,
      );
    }
  }

  return null;
}

(List<String>, List<List<String>>)? _parseCalendarTable(Element table) {
  final rows = <List<String>>[];
  for (final tr in table.querySelectorAll('tr')) {
    final cells = tr
        .querySelectorAll('td,th')
        .map(
          (td) => td.text
              .replaceAll('\u00a0', ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim(),
        )
        .toList();
    if (cells.any((c) => c.isNotEmpty)) rows.add(cells);
  }
  if (rows.isEmpty) return null;

  final maxCols = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
  final normalized = rows
      .map((r) => [...r, ...List<String>.filled(maxCols - r.length, '')])
      .toList();

  final firstText = normalized.first.join(' ');
  final hasHeader =
      RegExp(r'周次|星期|日期|月份|周').hasMatch(firstText) &&
      !RegExp(r'\d{4}[-/年]').hasMatch(
        firstText.substring(0, firstText.length > 20 ? 20 : firstText.length),
      );

  final columns = hasHeader
      ? normalized.first
            .asMap()
            .entries
            .map((e) => e.value.isEmpty ? '第${e.key + 1}列' : e.value)
            .toList()
      : List<String>.generate(maxCols, (i) => '第${i + 1}列');
  final body = (hasHeader ? normalized.sublist(1) : normalized)
      .where((r) => r.any((c) => c.isNotEmpty))
      .toList();

  return (columns, body);
}

String? detectTermStart(CalendarData calendar, {DateTime? now}) {
  if (calendar.kind != CalendarKind.table || calendar.rows.isEmpty) return null;
  final dates = <DateTime>[];
  for (final row in calendar.rows) {
    for (final cell in row) {
      final d = parseDate(cell);
      if (d != null) dates.add(d);
    }
  }
  if (dates.isEmpty) return null;

  final today = now ?? DateTime.now();
  final base = DateTime(today.year, today.month, today.day);
  DateTime? best;
  for (final date in dates) {
    final dayDiff = base
        .difference(DateTime(date.year, date.month, date.day))
        .inDays;
    if (dayDiff < 0) continue;
    final week = dayDiff ~/ 7 + 1;
    if (week >= 1 && week <= 30 && (best == null || date.isBefore(best))) {
      best = date;
    }
  }
  final fallback = dates.reduce((a, b) => a.isBefore(b) ? a : b);
  return formatDate(best ?? fallback);
}

String filenameOf(String disposition, String url) {
  final m =
      RegExp(
        r"filename\*=UTF-8''([^;]+)",
        caseSensitive: false,
      ).firstMatch(disposition) ??
      RegExp(
        r'filename="?([^";]+)"?',
        caseSensitive: false,
      ).firstMatch(disposition);
  if (m != null) {
    try {
      return Uri.decodeComponent(m.group(1)!);
    } catch (_) {
      return m.group(1)!;
    }
  }
  final path = Uri.tryParse(url)?.path ?? '';
  final last = path.split('/').last;
  return RegExp(
        r'\.(pdf|xls|xlsx|png|jpg|jpeg|doc|docx)$',
        caseSensitive: false,
      ).hasMatch(last)
      ? last
      : '校历';
}

// 供测试与外部使用，避免重复实现
List<Semester> semestersOf(String html) =>
    parseSemesters(html_parser.parse(html));
String? termStartOf(String html) {
  final cal = parseCalendarPage(html, 'https://jwxt.yitsd.edu.cn/');
  return cal == null ? null : detectTermStart(cal);
}

String prettyJson(Object data) =>
    const JsonEncoder.withIndent('  ').convert(data);

String _gradeText(Object? value) => value?.toString().trim() ?? '';

double? _gradeDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return double.tryParse(text);
}

/// 解析正方 V-9.0 学生成绩 JSON。
///
/// 接口返回 `{items: [...], totalResult, currentPage, totalPage, ...}`，
/// 成绩字段是中文教务系统的英文列名；这里统一转成 [GradeData]。
/// 若返回的是登录页或错误页，返回 null，由服务层给出可读提示。
GradeData? parseGradesJson(String body) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;

  final rawItems = decoded['items'] ?? decoded['rows'];
  if (rawItems is! List) return null;

  final records = <GradeRecord>[];
  final totalValue = decoded['totalResult'];
  var totalCount = totalValue is num
      ? totalValue.toInt()
      : int.tryParse(totalValue?.toString() ?? '') ?? rawItems.length;

  for (var i = 0; i < rawItems.length; i++) {
    final raw = rawItems[i];
    if (raw is! Map) continue;
    final item = raw.map((key, value) => MapEntry(key.toString(), value));

    final courseName = _gradeText(item['kcmc']);
    if (courseName.isEmpty) continue;

    final academicYear = _gradeText(item['xnmmc']);
    final semester = _gradeText(item['xqmmc']);
    final courseCode = _gradeText(item['kch']);
    final scoreText = _gradeText(item['cj']).isEmpty
        ? _gradeText(item['bfzcj'])
        : _gradeText(item['cj']);
    final numericScore =
        _gradeDouble(item['bfzcj']) ?? _gradeDouble(item['cj']);

    final key = _gradeText(item['key']).isNotEmpty
        ? _gradeText(item['key'])
        : '$academicYear|$semester|$courseCode|$courseName|$i';

    records.add(
      GradeRecord(
        key: key,
        academicYear: academicYear,
        semester: semester,
        courseCode: courseCode,
        courseName: courseName,
        courseType: _gradeText(item['kcxzmc']),
        credits: _gradeDouble(item['xf']) ?? 0,
        scoreText: scoreText.isEmpty ? '—' : scoreText,
        score: numericScore,
        gradePoint: _gradeDouble(item['jd']),
        remark: _gradeText(item['cjbz']),
        examType: _gradeText(item['ksxz']).isEmpty
            ? '正常'
            : _gradeText(item['ksxz']),
        courseAttribute: _gradeText(item['kcbj']),
        courseCategory: _gradeText(item['kclbmc']),
        teacher: _gradeText(item['jsxm']),
        department: _gradeText(item['kkbmmc']),
        degreeCourse: _gradeText(item['sfxwkc']) == '是',
        invalid: _gradeText(item['cjsfzf']) == '是',
      ),
    );
  }

  if (records.isNotEmpty && totalCount < records.length) {
    totalCount = records.length;
  }

  return GradeData(
    records: records,
    totalCount: totalCount,
    fetchedAt: DateTime.now(),
    warning: totalCount > records.length
        ? '已加载 ${records.length} / $totalCount 条成绩'
        : '',
  );
}

/// 解析「学生学业情况查询」首页培养方案树里的毕业学分要求。
///
/// 正方 V-9.0 会把培养方案树写进页面内嵌脚本，节点形如
/// `<li … fxfyqjd_id='父ID'>…<p class='title1' … yqzdxf='要求最低学分' yxxf='已获学分'>`，
/// 不一定是可直接查询的 DOM，因此这里在整段 HTML（含脚本文本）里匹配。
/// 根节点（`fxfyqjd_id` 为空）的 `yqzdxf` 即毕业所需总学分。
GraduationRequirement? parseGraduationRequirement(String body) {
  if (body.isEmpty) return null;
  final nodes = <String, _RequirementNode>{};
  final liPattern = RegExp(r'<li\b([^>]*)>', caseSensitive: false);
  for (final match in liPattern.allMatches(body)) {
    final attrs = _tagAttributes(match.group(1) ?? '');
    final parent = attrs['fxfyqjd_id'];
    if (parent == null) continue;
    final id = attrs['id'] ?? '${match.start}';
    if (nodes.containsKey(id)) continue;

    final end = match.end + 1200 < body.length ? match.end + 1200 : body.length;
    var window = body.substring(match.end, end);
    final nextLi = window.toLowerCase().indexOf('<li');
    if (nextLi >= 0) window = window.substring(0, nextLi);

    for (final pMatch in RegExp(
      r'<p\b([^>]*)>',
      caseSensitive: false,
    ).allMatches(window)) {
      final pAttrs = _tagAttributes(pMatch.group(1) ?? '');
      if (!pAttrs.containsKey('yqzdxf')) continue;
      final required = _creditValue(pAttrs['yqzdxf']);
      if (required == null || required <= 0) break;
      nodes[id] = _RequirementNode(
        id: id,
        parent: parent,
        required: required,
        earned: _creditValue(pAttrs['yxxf']) ?? 0,
      );
      break;
    }
  }
  if (nodes.isEmpty) return null;

  final children = <String, List<_RequirementNode>>{};
  for (final node in nodes.values) {
    children.putIfAbsent(node.parent, () => []).add(node);
  }
  // 根节点可能是没有学分的结构节点（`<p class='title1'>主修</p>`），
  // 它的 id 只在子节点的 fxfyqjd_id 里出现；这类父 ID 也按根处理。
  final rootIds = <String>{
    for (final node in nodes.values)
      if (node.parent.trim().isEmpty) node.id,
    for (final parent in children.keys)
      if (parent.trim().isNotEmpty && !nodes.containsKey(parent)) parent,
  };

  double? total;
  var rootEarned = 0.0;
  for (final rootId in rootIds) {
    final own = nodes[rootId];
    final double candidate;
    if (own != null && own.required > 0) {
      candidate = own.required;
    } else {
      final kids = children[rootId];
      if (kids == null || kids.isEmpty) continue;
      candidate = kids.fold<double>(0, (sum, node) => sum + node.required);
    }
    if (total == null || candidate > total) {
      total = candidate;
      rootEarned = own?.earned ?? 0;
    }
  }
  if (total == null) {
    for (final node in nodes.values) {
      if (total == null || node.required > total) total = node.required;
    }
  }
  if (total == null || total <= 0 || total > 400) return null;

  return GraduationRequirement(
    totalCredits: total,
    earnedCredits: rootEarned,
    fetchedAt: DateTime.now(),
  );
}

class _RequirementNode {
  const _RequirementNode({
    required this.id,
    required this.parent,
    required this.required,
    required this.earned,
  });

  final String id;
  final String parent;
  final double required;
  final double earned;
}

double? _creditValue(String? raw) {
  if (raw == null) return null;
  final text = raw.replaceAll('&nbsp;', '').trim();
  if (text.isEmpty) return null;
  return double.tryParse(text);
}

Map<String, String> _tagAttributes(String source) {
  final result = <String, String>{};
  final pattern = RegExp(
    r'''([A-Za-z_:][-A-Za-z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)')''',
  );
  for (final match in pattern.allMatches(source)) {
    result[match.group(1)!.toLowerCase()] =
        match.group(2) ?? match.group(3) ?? '';
  }
  return result;
}
