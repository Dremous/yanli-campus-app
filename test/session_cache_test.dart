import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/core/cache_store.dart';
import 'package:yanli_campus/core/local_cipher.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/core/secure_storage.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/session_store.dart';
import 'package:yanli_campus/models/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
  });

  test('登录会话 Cookie 可以加密读写和清除', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await SessionStore.saveCookies({
      'JSESSIONID': 'test-session',
      'route': 'test-route',
    });

    expect(await SessionStore.readCookies(), {
      'JSESSIONID': 'test-session',
      'route': 'test-route',
    });

    await SessionStore.clearCookies();
    expect(await SessionStore.readCookies(), isEmpty);
  });

  test('客户端可以导入和导出会话 Cookie', () {
    final client = JwxtClient()
      ..importCookies({'JSESSIONID': 'abc', 'route': 'def'});

    expect(client.exportCookies(), {'JSESSIONID': 'abc', 'route': 'def'});
    client.close();
  });

  test('清除 Cookie 会作废队列中的旧快照，不会在清除后写回', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await SessionStore.saveCookies({'JSESSIONID': 'old'});

    SessionStore.saveCookiesLater({'JSESSIONID': 'stale-1'});
    SessionStore.saveCookiesLater({'JSESSIONID': 'stale-2'});
    await SessionStore.clearCookies();

    expect(await SessionStore.readCookies(), isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(await SessionStore.readCookies(), isEmpty);
  });

  test('空 Cookie 快照可以清空存储且不会卡住后续写入与清除', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await SessionStore.saveCookies({'JSESSIONID': 'old'});

    SessionStore.saveCookiesLater({});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await SessionStore.readCookies(), isEmpty);

    SessionStore.saveCookiesLater({'JSESSIONID': 'new'});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await SessionStore.readCookies(), {'JSESSIONID': 'new'});

    await SessionStore.clearCookies().timeout(const Duration(seconds: 2));
    expect(await SessionStore.readCookies(), isEmpty);
  });

  test('课表缓存往返不丢失课程与学期', () async {
    SharedPreferences.setMockInitialValues({});
    final data = ScheduleData(
      semesters: const [
        Semester(value: '2026|3', label: '2026-2027学年第一学期', selected: true),
      ],
      currentSemester: const Semester(
        value: '2026|3',
        label: '2026-2027学年第一学期',
        selected: true,
      ),
      days: const [DayInfo(index: 1, label: '星期一', short: '一')],
      sections: const [
        Section(index: 1, label: '第1节', start: '08:00', end: '08:45'),
      ],
      courses: const [
        Course(
          id: 'course-1',
          name: '数据库原理及应用',
          day: 1,
          startSection: 1,
          endSection: 2,
          span: 2,
          weeks: [1, 2, 3],
          weekText: '1-3周',
          raw: '数据库原理及应用',
          color: 1,
          teacher: '张老师',
          room: 'A101',
        ),
      ],
      empty: false,
      warning: '',
      termStartDate: '2026-08-31',
      currentWeek: 10,
      fetchedAt: DateTime(2026, 11, 30, 9),
      profile: const Profile(
        xh: 'test-user',
        xm: '测试同学',
        college: '信息工程学院',
        major: '计算机科学与技术',
        className: '计科 2301 班',
        gradeYear: '2023',
      ),
    );

    await CacheStore.saveSchedule('test-user', data);
    final cached = await CacheStore.readSchedule('test-user');

    expect(cached, isNotNull);
    expect(cached!.courses.single.name, '数据库原理及应用');
    expect(cached.currentSemester?.value, '2026|3');
    expect(cached.profile?.displayName, '测试同学');
    expect(cached.profile?.college, '信息工程学院');
    expect(cached.profile?.major, '计算机科学与技术');
    expect(cached.profile?.className, '计科 2301 班');
    expect(cached.profile?.gradeYear, '2023');
    expect(cached.termStartDate, '2026-08-31');
    expect(cached.fetchedAt, DateTime(2026, 11, 30, 9));
  });

  test('校历缓存保留表格和图片', () async {
    SharedPreferences.setMockInitialValues({});
    final data = CalendarData(
      kind: CalendarKind.table,
      title: '2026-2027学年校历',
      columns: const ['周次', '日期'],
      rows: const [
        ['1', '08-31'],
      ],
      imageBytes: Uint8List.fromList([1, 2, 3]),
      termStartDate: '2026-08-31',
      holidayDates: const {'09-25', '10-01'},
    );

    await CacheStore.saveCalendar('test-user', data);
    final cached = await CacheStore.readCalendar('test-user');

    expect(cached, isNotNull);
    expect(cached!.title, '2026-2027学年校历');
    expect(cached.rows.single, ['1', '08-31']);
    expect(cached.imageBytes, Uint8List.fromList([1, 2, 3]));
    expect(cached.termStartDate, '2026-08-31');
    expect(cached.holidayDates, {'09-25', '10-01'});
  });

  test('损坏的校历缓存会删除并返回空，不影响其他缓存', () async {
    SharedPreferences.setMockInitialValues({
      'jwxt_cache_v1_calendar_test-user': jsonEncode({
        'kind': 'image',
        'title': '损坏校历',
        'columns': <String>[],
        'rows': <List<String>>[],
        'imageBytes': 'not-valid-base64!!',
        'holidayDates': <String>[],
      }),
    });

    expect(await CacheStore.readCalendar('test-user'), isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jwxt_cache_v1_calendar_test-user'), isNull);
    expect(prefs.getString('jwxt_cache_v2_calendar_test-user'), isNull);
  });

  test('校历缓存列数不足时会补齐列与行', () async {
    SharedPreferences.setMockInitialValues({});
    final data = CalendarData(
      kind: CalendarKind.table,
      title: '列数不一致校历',
      columns: const ['周次'],
      rows: const [
        ['1', '备注'],
        ['2'],
      ],
    );

    await CacheStore.saveCalendar('test-user', data);
    final cached = await CacheStore.readCalendar('test-user');

    expect(cached, isNotNull);
    expect(cached!.columns, ['周次', '第2列']);
    expect(cached.rows, [
      ['1', '备注'],
      ['2', ''],
    ]);
  });

  test('空列表格校历缓存会被视为损坏并删除', () async {
    SharedPreferences.setMockInitialValues({});
    await CacheStore.saveCalendar(
      'test-user',
      const CalendarData(
        kind: CalendarKind.table,
        title: '空表校历',
        columns: [],
        rows: [],
      ),
    );
    expect(await CacheStore.readCalendar('test-user'), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jwxt_cache_v2_calendar_test-user'), isNull);
    expect(prefs.getString('jwxt_cache_v1_calendar_test-user'), isNull);
  });

  test('清理后迟到的缓存写入不会落盘', () async {
    SharedPreferences.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
    addTearDown(() {
      LocalCipher.resetKeyCacheForTesting();
      LocalCipher.resetStorageOverridesForTesting();
    });
    final keyStarted = Completer<void>();
    final keyGate = Completer<String?>();
    LocalCipher.readKeyOverrideForTesting = (_) {
      if (!keyStarted.isCompleted) keyStarted.complete();
      return keyGate.future;
    };

    final save = CacheStore.saveGrades(
      'late-user',
      GradeData(
        records: const [],
        totalCount: 1,
        fetchedAt: DateTime(2027, 1, 2),
      ),
    );
    await keyStarted.future;
    await CacheStore.clearAll();
    keyGate.complete(base64Encode(List<int>.filled(32, 7)));
    await save;

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jwxt_cache_v2_grades_late-user'), isNull);
  });

  test('清理后迟到的身份写入会被回滚删除', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    addTearDown(resetSecureStorageOverridesForTesting);
    final writeStarted = Completer<void>();
    final writeGate = Completer<void>();
    secureStorageWriteOverrideForTesting = (key, value) async {
      if (!writeStarted.isCompleted) writeStarted.complete();
      await writeGate.future;
      await secureStorage.write(key: key, value: value);
    };

    final save = ProfileStore.saveIdentity(
      username: 'late-user',
      profile: const Profile(xh: 'late-user', xm: '迟到写入'),
    );
    await writeStarted.future;
    await ProfileStore.clear();
    writeGate.complete();
    await save;

    expect(await ProfileStore.read(), isNull);
  });

  test('成绩缓存保留成绩与统计字段', () async {
    SharedPreferences.setMockInitialValues({});
    final data = GradeData(
      records: const [
        GradeRecord(
          key: 'grade-1',
          academicYear: '2026-2027',
          semester: '1',
          courseCode: 'DB001',
          courseName: '数据库原理及应用',
          courseType: '必修',
          credits: 3,
          scoreText: '92',
          score: 92,
          gradePoint: 4.2,
          examType: '正常',
          degreeCourse: true,
        ),
      ],
      totalCount: 1,
      fetchedAt: DateTime(2026, 11, 30, 10),
    );

    await CacheStore.saveGrades('test-user', data);
    final cached = await CacheStore.readGrades('test-user');

    expect(cached, isNotNull);
    expect(cached!.records.single.courseName, '数据库原理及应用');
    expect(cached.records.single.score, 92);
    expect(cached.records.single.degreeCourse, isTrue);
    expect(cached.earnedCredits, 3);
  });

  test('缓存按学号隔离并可单独清理', () async {
    SharedPreferences.setMockInitialValues({});
    final data = GradeData(
      records: const [],
      totalCount: 0,
      fetchedAt: DateTime(2026, 11, 30),
    );

    await CacheStore.saveGrades('user-a', data);
    await CacheStore.saveGrades('user-b', data);
    expect(await CacheStore.readGrades('user-a'), isNotNull);

    await CacheStore.clearUser('user-a');
    expect(await CacheStore.readGrades('user-a'), isNull);
    expect(await CacheStore.readGrades('user-b'), isNotNull);
  });

  test('课表、成绩缓存不会以明文写入 SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final data = GradeData(
      records: const [
        GradeRecord(
          key: 'grade-1',
          academicYear: '2026-2027',
          semester: '1',
          courseName: '数据库原理及应用',
          teacher: '张老师',
          credits: 3,
          scoreText: '92',
        ),
      ],
      totalCount: 1,
      fetchedAt: DateTime(2026, 11, 30),
    );

    await CacheStore.saveGrades('test-user', data);
    final prefs = await SharedPreferences.getInstance();
    final dump = prefs
        .getKeys()
        .map((key) => prefs.get(key).toString())
        .join('\n');

    expect(dump, isNot(contains('数据库原理及应用')));
    expect(dump, isNot(contains('张老师')));
  });

  test('旧版明文身份会迁移到安全存储并删除明文', () async {
    SharedPreferences.setMockInitialValues({
      'jwxt_username': 'test-user',
      'jwxt_profile_xh': 'test-user',
      'jwxt_profile_xm': '测试同学',
      'jwxt_term_start': '2026-08-31',
    });

    final profile = await ProfileStore.read();
    expect(profile, isNotNull);
    expect(profile!.username, 'test-user');
    expect(profile.profile.displayName, '测试同学');
    expect(profile.termStart, '2026-08-31');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jwxt_username'), isNull);
    expect(prefs.getString('jwxt_profile_xm'), isNull);
    expect(await secureStorage.read(key: 'jwxt_profile_v1'), isNotNull);
  });

  test('旧版明文成绩缓存会迁移为加密缓存', () async {
    SharedPreferences.setMockInitialValues({
      'jwxt_cache_v1_grades_test-user': jsonEncode({
        'records': [
          {
            'key': 'grade-1',
            'courseName': '数据库原理及应用',
            'credits': 3,
            'scoreText': '92',
          },
        ],
        'totalCount': 1,
        'fetchedAt': '2026-11-30T10:00:00.000',
        'warning': '',
        'demo': false,
      }),
    });

    final cached = await CacheStore.readGrades('test-user');
    expect(cached, isNotNull);
    expect(cached!.records.single.courseName, '数据库原理及应用');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jwxt_cache_v1_grades_test-user'), isNull);
    final encrypted = prefs.getString('jwxt_cache_v2_grades_test-user');
    expect(encrypted, isNotNull);
    expect(encrypted, isNot(contains('数据库原理及应用')));
  });

  test('加密缓存被挪到其他学号下会解密失败', () async {
    SharedPreferences.setMockInitialValues({});
    final data = GradeData(
      records: const [
        GradeRecord(
          key: 'grade-1',
          academicYear: '2026-2027',
          semester: '1',
          courseName: '数据库原理及应用',
          scoreText: '92',
        ),
      ],
      totalCount: 1,
      fetchedAt: DateTime(2026, 11, 30),
    );
    await CacheStore.saveGrades('user-a', data);

    final prefs = await SharedPreferences.getInstance();
    final encrypted = prefs.getString('jwxt_cache_v2_grades_user-a');
    expect(encrypted, isNotNull);
    await prefs.setString('jwxt_cache_v2_grades_user-b', encrypted!);

    expect(await CacheStore.readGrades('user-b'), isNull);
    expect(prefs.getString('jwxt_cache_v2_grades_user-b'), isNull);
  });

  test('主密钥读取失败时保留缓存密文，写入也会跳过，恢复后可读取', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
    final original = GradeData(
      records: const [],
      totalCount: 7,
      fetchedAt: DateTime(2027, 1, 2),
    );
    await CacheStore.saveGrades('u1', original);
    final prefs = await SharedPreferences.getInstance();
    const cacheKey = 'jwxt_cache_v2_grades_u1';
    final before = prefs.getString(cacheKey);
    expect(before, isNotEmpty);

    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.readKeyOverrideForTesting = (_) async {
      throw StateError('keychain unavailable');
    };
    expect(await CacheStore.readGrades('u1'), isNull);
    expect(prefs.getString(cacheKey), before);

    await CacheStore.saveGrades(
      'u1',
      GradeData(
        records: const [],
        totalCount: 99,
        fetchedAt: DateTime(2027, 1, 3),
      ),
    );
    expect(prefs.getString(cacheKey), before);

    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
    final restored = await CacheStore.readGrades('u1');
    expect(restored, isNotNull);
    expect(restored!.totalCount, 7);
  });
}
