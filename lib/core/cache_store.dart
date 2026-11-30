import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// 课表、校历、成绩的本地缓存。按学号隔离，只保存在本机。
///
/// 启动时直接读缓存，只有用户主动刷新时才请求教务系统。
class CacheStore {
  CacheStore._();

  static const _prefix = 'jwxt_cache_v1';

  static String _key(String kind, String username) {
    final user = username.isEmpty ? 'anonymous' : username;
    return '${_prefix}_${kind}_$user';
  }

  static Future<void> saveSchedule(String username, ScheduleData data) async {
    if (data.demo) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key('schedule', username),
      jsonEncode(_scheduleToJson(data)),
    );
  }

  static Future<ScheduleData?> readSchedule(String username) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key('schedule', username));
    if (raw == null || raw.isEmpty) return null;
    try {
      return _scheduleFromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_key('schedule', username));
      return null;
    }
  }

  static Future<void> saveCalendar(String username, CalendarData data) async {
    if (data.demo) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key('calendar', username),
      jsonEncode(_calendarToJson(data)),
    );
  }

  static Future<CalendarData?> readCalendar(String username) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key('calendar', username));
    if (raw == null || raw.isEmpty) return null;
    try {
      return _calendarFromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_key('calendar', username));
      return null;
    }
  }

  static Future<void> saveGrades(String username, GradeData data) async {
    if (data.demo) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key('grades', username),
      jsonEncode(_gradesToJson(data)),
    );
  }

  static Future<GradeData?> readGrades(String username) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key('grades', username));
    if (raw == null || raw.isEmpty) return null;
    try {
      return _gradesFromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_key('grades', username));
      return null;
    }
  }

  static Future<void> clearUser(String username) async {
    final prefs = await SharedPreferences.getInstance();
    for (final kind in ['schedule', 'calendar', 'grades']) {
      await prefs.remove(_key(kind, username));
    }
  }

  static Map<String, dynamic> _scheduleToJson(ScheduleData data) => {
    'semesters': data.semesters.map(_semesterToJson).toList(),
    'currentSemester': data.currentSemester == null
        ? null
        : _semesterToJson(data.currentSemester!),
    'days': data.days.map(_dayToJson).toList(),
    'sections': data.sections.map(_sectionToJson).toList(),
    'courses': data.courses.map(_courseToJson).toList(),
    'empty': data.empty,
    'warning': data.warning,
    'termStartDate': data.termStartDate,
    'currentWeek': data.currentWeek,
    'fetchedAt': data.fetchedAt.toIso8601String(),
    'profile': data.profile == null ? null : _profileToJson(data.profile!),
    'demo': data.demo,
  };

  static ScheduleData _scheduleFromJson(Map<String, dynamic> json) {
    final semesters = _list(json['semesters'])
        .map((item) => _semesterFromJson(_map(item)))
        .toList();
    final current = json['currentSemester'] == null
        ? null
        : _semesterFromJson(_map(json['currentSemester']));
    return ScheduleData(
      semesters: semesters,
      currentSemester: current,
      days: _list(json['days'])
          .map((item) => _dayFromJson(_map(item)))
          .toList(),
      sections: _list(json['sections'])
          .map((item) => _sectionFromJson(_map(item)))
          .toList(),
      courses: _list(json['courses'])
          .map((item) => _courseFromJson(_map(item)))
          .toList(),
      empty: json['empty'] == true,
      warning: _string(json['warning']),
      termStartDate: _string(json['termStartDate']),
      currentWeek: _int(json['currentWeek']),
      fetchedAt: _date(json['fetchedAt']),
      profile: json['profile'] == null
          ? null
          : _profileFromJson(_map(json['profile'])),
      demo: json['demo'] == true,
    );
  }

  static Map<String, dynamic> _semesterToJson(Semester value) => {
    'value': value.value,
    'label': value.label,
    'selected': value.selected,
  };

  static Semester _semesterFromJson(Map<String, dynamic> json) => Semester(
    value: _string(json['value']),
    label: _string(json['label']),
    selected: json['selected'] == true,
  );

  static Map<String, dynamic> _dayToJson(DayInfo value) => {
    'index': value.index,
    'label': value.label,
    'short': value.short,
  };

  static DayInfo _dayFromJson(Map<String, dynamic> json) => DayInfo(
    index: _int(json['index']),
    label: _string(json['label']),
    short: _string(json['short']),
  );

  static Map<String, dynamic> _sectionToJson(Section value) => {
    'index': value.index,
    'label': value.label,
    'start': value.start,
    'end': value.end,
  };

  static Section _sectionFromJson(Map<String, dynamic> json) => Section(
    index: _int(json['index']),
    label: _string(json['label']),
    start: _string(json['start']),
    end: _string(json['end']),
  );

  static Map<String, dynamic> _courseToJson(Course value) => {
    'id': value.id,
    'name': value.name,
    'day': value.day,
    'startSection': value.startSection,
    'endSection': value.endSection,
    'span': value.span,
    'weeks': value.weeks,
    'weekText': value.weekText,
    'raw': value.raw,
    'color': value.color,
    'teacher': value.teacher,
    'room': value.room,
  };

  static Course _courseFromJson(Map<String, dynamic> json) => Course(
    id: _string(json['id']),
    name: _string(json['name']),
    day: _int(json['day']),
    startSection: _int(json['startSection']),
    endSection: _int(json['endSection']),
    span: _int(json['span']),
    weeks: _list(json['weeks']).map(_int).toList(),
    weekText: _string(json['weekText']),
    raw: _string(json['raw']),
    color: _int(json['color']),
    teacher: _string(json['teacher']),
    room: _string(json['room']),
  );

  static Map<String, dynamic> _profileToJson(Profile value) => {
    'xh': value.xh,
    'xm': value.xm,
    'demo': value.demo,
  };

  static Profile _profileFromJson(Map<String, dynamic> json) => Profile(
    xh: _string(json['xh']),
    xm: _string(json['xm']),
    demo: json['demo'] == true,
  );

  static Map<String, dynamic> _calendarToJson(CalendarData data) => {
    'kind': data.kind.name,
    'title': data.title,
    'columns': data.columns,
    'rows': data.rows,
    'remoteUrl': data.remoteUrl,
    'filename': data.filename,
    'imageBytes': data.imageBytes == null
        ? null
        : base64Encode(data.imageBytes!),
    'termStartDate': data.termStartDate,
    'demo': data.demo,
  };

  static CalendarData _calendarFromJson(Map<String, dynamic> json) {
    final kindName = _string(json['kind']);
    final kind = CalendarKind.values.firstWhere(
      (value) => value.name == kindName,
      orElse: () => CalendarKind.table,
    );
    final image = _string(json['imageBytes']);
    return CalendarData(
      kind: kind,
      title: _string(json['title']),
      columns: _list(json['columns']).map(_string).toList(),
      rows: _list(json['rows'])
          .map((row) => _list(row).map(_string).toList())
          .toList(),
      remoteUrl: _string(json['remoteUrl']),
      filename: _string(json['filename']),
      imageBytes: image.isEmpty
          ? null
          : Uint8List.fromList(base64Decode(image)),
      termStartDate: _string(json['termStartDate']),
      demo: json['demo'] == true,
    );
  }

  static Map<String, dynamic> _gradesToJson(GradeData data) => {
    'records': data.records.map(_gradeRecordToJson).toList(),
    'totalCount': data.totalCount,
    'fetchedAt': data.fetchedAt.toIso8601String(),
    'warning': data.warning,
    'demo': data.demo,
  };

  static GradeData _gradesFromJson(Map<String, dynamic> json) => GradeData(
    records: _list(json['records'])
        .map((item) => _gradeRecordFromJson(_map(item)))
        .toList(),
    totalCount: _int(json['totalCount']),
    fetchedAt: _date(json['fetchedAt']),
    warning: _string(json['warning']),
    demo: json['demo'] == true,
  );

  static Map<String, dynamic> _gradeRecordToJson(GradeRecord value) => {
    'key': value.key,
    'academicYear': value.academicYear,
    'semester': value.semester,
    'courseCode': value.courseCode,
    'courseName': value.courseName,
    'courseType': value.courseType,
    'credits': value.credits,
    'scoreText': value.scoreText,
    'score': value.score,
    'gradePoint': value.gradePoint,
    'remark': value.remark,
    'examType': value.examType,
    'courseAttribute': value.courseAttribute,
    'courseCategory': value.courseCategory,
    'teacher': value.teacher,
    'department': value.department,
    'degreeCourse': value.degreeCourse,
    'invalid': value.invalid,
  };

  static GradeRecord _gradeRecordFromJson(Map<String, dynamic> json) =>
      GradeRecord(
        key: _string(json['key']),
        academicYear: _string(json['academicYear']),
        semester: _string(json['semester']),
        courseCode: _string(json['courseCode']),
        courseName: _string(json['courseName']),
        courseType: _string(json['courseType']),
        credits: _double(json['credits']),
        scoreText: _string(json['scoreText']),
        score: _nullableDouble(json['score']),
        gradePoint: _nullableDouble(json['gradePoint']),
        remark: _string(json['remark']),
        examType: _string(json['examType']),
        courseAttribute: _string(json['courseAttribute']),
        courseCategory: _string(json['courseCategory']),
        teacher: _string(json['teacher']),
        department: _string(json['department']),
        degreeCourse: json['degreeCourse'] == true,
        invalid: json['invalid'] == true,
      );

  static List<dynamic> _list(Object? value) => value is List ? value : const [];

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  static String _string(Object? value) => value is String ? value : '';

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static double _double(Object? value) => value is num ? value.toDouble() : 0;

  static double? _nullableDouble(Object? value) =>
      value is num ? value.toDouble() : null;

  static DateTime _date(Object? value) {
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime(1970);
    }
    return DateTime(1970);
  }
}
