import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'local_cipher.dart';

/// 课表、校历、成绩的本地缓存。按学号隔离，只保存在本机。
///
/// 业务 JSON 用 AES-256-GCM 加密后写入 SharedPreferences，
/// 主密钥保存在系统安全存储里。启动时直接读缓存，只有用户主动刷新时才请求教务系统。
class CacheStore {
  CacheStore._();

  static const _prefix = 'jwxt_cache_v2';
  static const _legacyPrefix = 'jwxt_cache_v1';
  static const _kinds = ['schedule', 'calendar', 'grades'];

  /// 清理代际：清理后旧代际的异步写入不再落盘。
  static int _generation = 0;

  static String _key(String kind, String username) {
    final user = username.isEmpty ? 'anonymous' : username;
    return '${_prefix}_${kind}_$user';
  }

  static String _legacyKey(String kind, String username) {
    final user = username.isEmpty ? 'anonymous' : username;
    return '${_legacyPrefix}_${kind}_$user';
  }

  static String _aad(String kind, String username) {
    final user = username.isEmpty ? 'anonymous' : username;
    return 'cache:$kind:$user';
  }

  static Future<void> saveSchedule(String username, ScheduleData data) async {
    if (data.demo) return;
    await _writeJson(
      'schedule',
      username,
      _scheduleToJson(data),
      generation: _generation,
    );
  }

  static Future<ScheduleData?> readSchedule(String username) {
    return _readParsed('schedule', username, _scheduleFromJson);
  }

  static Future<void> saveCalendar(String username, CalendarData data) async {
    if (data.demo) return;
    await _writeJson(
      'calendar',
      username,
      _calendarToJson(data),
      generation: _generation,
    );
  }

  static Future<CalendarData?> readCalendar(String username) {
    return _readParsed('calendar', username, _calendarFromJson);
  }

  static Future<void> saveGrades(String username, GradeData data) async {
    if (data.demo) return;
    await _writeJson(
      'grades',
      username,
      _gradesToJson(data),
      generation: _generation,
    );
  }

  static Future<GradeData?> readGrades(String username) {
    return _readParsed('grades', username, _gradesFromJson);
  }

  static Future<T?> _readParsed<T>(
    String kind,
    String username,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final json = await _readJson(kind, username);
    if (json == null) return null;
    try {
      return parse(json);
    } catch (error) {
      await _discard(kind, username);
      debugPrint('$kind 缓存损坏，已删除：$error');
      return null;
    }
  }

  static Future<void> _discard(String kind, String username) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(kind, username));
      await prefs.remove(_legacyKey(kind, username));
    } catch (error) {
      debugPrint('删除损坏缓存失败：$error');
    }
  }

  /// 把旧版明文缓存全部迁移为加密缓存，包含同设备上其他学号的缓存。
  static Future<void> migrateLegacyAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final kind in _kinds) {
      final marker = '${_legacyPrefix}_${kind}_';
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith(marker))
          .toList();
      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) {
          await prefs.remove(key);
          continue;
        }
        final username = key.substring(marker.length);
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) throw const FormatException('缓存格式错误');
          final encrypted = await LocalCipher.encryptString(
            raw,
            aad: _aad(kind, username),
          );
          await prefs.setString(_key(kind, username), encrypted);
          await prefs.remove(key);
        } on LocalCipherUnavailable catch (error) {
          // 主密钥暂不可用时保留旧明文缓存，等下次可用再迁移。
          debugPrint('迁移旧缓存已暂停：$error');
          return;
        } catch (error) {
          // 无法解析的旧缓存直接丢弃；加密失败则保留原值，下次再试。
          if (error is FormatException) await prefs.remove(key);
          debugPrint('迁移旧缓存失败：$error');
        }
      }
    }
  }

  static Future<void> clearUser(String username) async {
    _generation++;
    final prefs = await SharedPreferences.getInstance();
    for (final kind in _kinds) {
      await prefs.remove(_key(kind, username));
      await prefs.remove(_legacyKey(kind, username));
    }
  }

  /// 清除当前设备上所有学号的业务缓存，用于“清除本地数据”。
  static Future<void> clearAll() async {
    _generation++;
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs
        .getKeys()
        .where(
          (key) =>
              key.startsWith('${_prefix}_') ||
              key.startsWith('${_legacyPrefix}_'),
        )
        .toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  static Future<void> _writeJson(
    String kind,
    String username,
    Map<String, dynamic> data, {
    int? generation,
  }) async {
    final expected = generation ?? _generation;
    if (expected != _generation) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encrypted = await LocalCipher.encryptString(
        jsonEncode(data),
        aad: _aad(kind, username),
      );
      if (expected != _generation) return;
      await prefs.setString(_key(kind, username), encrypted);
      if (expected != _generation) {
        // 写入期间发生清理：仅在当前值仍是本次内容时删除，避免误删新数据。
        if (prefs.getString(_key(kind, username)) == encrypted) {
          await prefs.remove(_key(kind, username));
        }
        return;
      }
      await prefs.remove(_legacyKey(kind, username));
    } on LocalCipherUnavailable catch (error) {
      // 主密钥暂不可用时跳过写入，不改动已有密文。
      debugPrint('本地主密钥暂不可用，跳过写入缓存：$error');
    } catch (error) {
      // 加密存储不可用时不影响本次刷新展示，只是下次打开没有缓存。
      debugPrint('保存加密缓存失败：$error');
    }
  }

  static Future<Map<String, dynamic>?> _readJson(
    String kind,
    String username,
  ) async {
    final generation = _generation;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(kind, username));

    if (raw != null && raw.isNotEmpty) {
      try {
        final plain = await LocalCipher.decryptString(
          raw,
          aad: _aad(kind, username),
        );
        final decoded = jsonDecode(plain);
        if (decoded is! Map) throw const FormatException('缓存格式错误');
        return Map<String, dynamic>.from(decoded);
      } on LocalCipherUnavailable catch (error) {
        // 主密钥读取失败时不能把现有密文当成损坏缓存删除。
        debugPrint('本地主密钥暂不可用，保留现有缓存：$error');
        return null;
      } catch (error) {
        await prefs.remove(_key(kind, username));
        debugPrint('加密缓存损坏，已删除：$error');
      }
    }

    final legacy = prefs.getString(_legacyKey(kind, username));
    if (legacy == null || legacy.isEmpty) return null;
    try {
      final decoded = jsonDecode(legacy);
      if (decoded is! Map) throw const FormatException('缓存格式错误');
      final data = Map<String, dynamic>.from(decoded);
      await _writeJson(kind, username, data, generation: generation);
      return data;
    } catch (error) {
      await prefs.remove(_legacyKey(kind, username));
      debugPrint('旧缓存损坏，已删除：$error');
      return null;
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
    'gender': value.gender,
    'college': value.college,
    'major': value.major,
    'class_name': value.className,
    'grade_year': value.gradeYear,
    'enrollment_date': value.enrollmentDate,
    'student_status': value.studentStatus,
  };

  static Profile _profileFromJson(Map<String, dynamic> json) => Profile(
    xh: _string(json['xh']),
    xm: _string(json['xm']),
    demo: json['demo'] == true,
    gender: _string(json['gender']),
    college: _string(json['college']),
    major: _string(json['major']),
    className: _string(json['class_name']),
    gradeYear: _string(json['grade_year']),
    enrollmentDate: _string(json['enrollment_date']),
    studentStatus: _string(json['student_status']),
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
    'holidayDates': data.holidayDates.toList()..sort(),
    'demo': data.demo,
  };

  static CalendarData _calendarFromJson(Map<String, dynamic> json) {
    final kindName = _string(json['kind']);
    final kind = CalendarKind.values.firstWhere(
      (value) => value.name == kindName,
      orElse: () => CalendarKind.table,
    );
    final image = _string(json['imageBytes']);
    final rawColumns = _list(json['columns']).map(_string).toList();
    final rawRows = _list(json['rows'])
        .map((row) => _list(row).map(_string).toList())
        .toList();
    var columnCount = rawColumns.length;
    for (final row in rawRows) {
      if (row.length > columnCount) columnCount = row.length;
    }
    final columns = List<String>.from(rawColumns);
    while (columns.length < columnCount) {
      columns.add('第${columns.length + 1}列');
    }
    if (kind == CalendarKind.table && columns.isEmpty) {
      throw const FormatException('校历表格缺少列信息');
    }
    final rows = rawRows
        .map((row) {
          if (row.length >= columnCount) return row;
          return [
            ...row,
            for (var i = row.length; i < columnCount; i++) '',
          ];
        })
        .toList();
    return CalendarData(
      kind: kind,
      title: _string(json['title']),
      columns: columns,
      rows: rows,
      remoteUrl: _string(json['remoteUrl']),
      filename: _string(json['filename']),
      imageBytes: image.isEmpty
          ? null
          : Uint8List.fromList(base64Decode(image)),
      termStartDate: _string(json['termStartDate']),
      holidayDates: _list(json['holidayDates']).map(_string).toSet(),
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
