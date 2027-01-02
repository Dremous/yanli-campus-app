import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/cache_store.dart';
import 'package:yanli_campus/core/local_cipher.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/electricity/electricity_store.dart';
import 'package:yanli_campus/jwxt/errors.dart';
import 'package:yanli_campus/jwxt/session_store.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/calendar_view.dart';
import 'package:yanli_campus/pages/home_page.dart';
import 'package:yanli_campus/pages/login_page.dart';
import 'package:yanli_campus/pages/schedule_view.dart';

class _GatedStorage extends TestFlutterSecureStoragePlatform {
  _GatedStorage(super.data);

  final gate = Completer<void>();

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async {
    await gate.future;
    return super.read(key: key, options: options);
  }
}

ScheduleData _schedule(String courseName, {required Profile profile}) {
  return ScheduleData(
    semesters: const [
      Semester(value: '2026|3', label: '2026-2027学年第一学期'),
    ],
    currentSemester: const Semester(
      value: '2026|3',
      label: '2026-2027学年第一学期',
      selected: true,
    ),
    days: const [DayInfo(index: 1, label: '周一', short: '一')],
    sections: const [
      Section(index: 1, label: '第1节', start: '08:00', end: '08:45'),
    ],
    courses: [
      Course(
        id: courseName,
        name: courseName,
        day: 1,
        startSection: 1,
        endSection: 1,
        span: 1,
        weeks: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
        weekText: '1-16周',
        raw: '',
        color: 0,
      ),
    ],
    empty: false,
    warning: '',
    termStartDate: '2026-08-31',
    currentWeek: 11,
    fetchedAt: DateTime(2027, 1, 2),
    profile: profile,
  );
}

class _RestoreRaceSession extends AppSession {
  _RestoreRaceSession()
    : super(
        profile: const Profile(xh: '2024001', xm: '新同学'),
        username: '2024001',
        remember: true,
      );

  final scheduleCompleter = Completer<ScheduleData>();
  int loadScheduleCalls = 0;

  @override
  Future<void> ensureLoggedIn() async {}

  @override
  Future<ScheduleData> loadSchedule({String? semester}) {
    loadScheduleCalls++;
    return scheduleCompleter.future;
  }
}

class _CountingSession extends AppSession {
  _CountingSession()
    : super(
        profile: const Profile(xh: '2024001', xm: '测试同学'),
        username: '2024001',
        remember: false,
      );

  final scheduleCompleter = Completer<ScheduleData>();
  int loadScheduleCalls = 0;

  @override
  Future<void> ensureLoggedIn() async {}

  @override
  Future<ScheduleData> loadSchedule({String? semester}) {
    loadScheduleCalls++;
    return scheduleCompleter.future;
  }
}

Semester _testCurrentSemester() {
  final current = currentAcademicSemester(DateTime.now());
  final year = current.academicYearStart;
  final isSecond = current.termNumber == 2;
  return Semester(
    value: current.value,
    label: '$year-${year + 1}学年${isSecond ? '第二学期' : '第一学期'}',
    selected: true,
  );
}

Semester _testPreviousSemester() {
  final current = currentAcademicSemester(DateTime.now());
  final year = current.academicYearStart;
  if (current.termNumber == 2) {
    return Semester(
      value: '$year|3',
      label: '$year-${year + 1}学年第一学期',
    );
  }
  return Semester(
    value: '${year - 1}|12',
    label: '${year - 1}-$year学年第二学期',
  );
}

String _testCalendarTitle(Semester current) {
  final year = current.academicYearStart;
  final term = current.termNumber == 2 ? '第二' : '第一';
  return '$year-${year + 1}学年$term学期教学周历';
}

class _CalendarSwitchSession extends AppSession {
  _CalendarSwitchSession()
    : super(
        profile: const Profile(xh: '2024001', xm: '测试同学'),
        username: '2024001',
        remember: false,
      );

  final calendarLabels = <String?>[];
  int calendarCalls = 0;

  @override
  Future<void> ensureLoggedIn() async {}

  @override
  Future<ScheduleData> loadSchedule({String? semester}) async {
    final current = _testCurrentSemester();
    final previous = _testPreviousSemester();
    return ScheduleData(
      semesters: [current, previous],
      currentSemester: current,
      days: const [DayInfo(index: 1, label: '周一', short: '一')],
      sections: const [
        Section(index: 1, label: '第1节', start: '08:00', end: '08:45'),
      ],
      courses: const [],
      empty: true,
      warning: '',
      termStartDate: '2026-08-31',
      currentWeek: 11,
      fetchedAt: DateTime(2027, 1, 2),
      profile: const Profile(xh: '2024001', xm: '测试同学'),
    );
  }

  @override
  Future<CalendarData> loadCalendar({
    String? semesterLabel,
    String? termStart,
  }) async {
    calendarCalls++;
    calendarLabels.add(semesterLabel);
    if (calendarCalls == 2) {
      throw JwxtException('NETWORK', '校历加载失败');
    }
    return CalendarData(
      kind: CalendarKind.table,
      title: _testCalendarTitle(_testCurrentSemester()),
      columns: const ['周次', '周一'],
      rows: const [
        ['第1周', '08/31'],
      ],
      termStartDate: '2026-08-31',
    );
  }
}

class _CalendarRollbackRaceSession extends AppSession {
  _CalendarRollbackRaceSession()
    : super(
        profile: const Profile(xh: '2024001', xm: '测试同学'),
        username: '2024001',
        remember: false,
      );

  final calendarCompleter = Completer<CalendarData>();
  int calendarCalls = 0;

  @override
  Future<void> ensureLoggedIn() async {}

  @override
  Future<ScheduleData> loadSchedule({String? semester}) async {
    final current = _testCurrentSemester();
    final previous = _testPreviousSemester();
    return ScheduleData(
      semesters: [current, previous],
      currentSemester: current,
      days: const [DayInfo(index: 1, label: '周一', short: '一')],
      sections: const [
        Section(index: 1, label: '第1节', start: '08:00', end: '08:45'),
      ],
      courses: const [],
      empty: true,
      warning: '',
      termStartDate: '2026-08-31',
      currentWeek: 11,
      fetchedAt: DateTime(2027, 1, 2),
      profile: const Profile(xh: '2024001', xm: '测试同学'),
    );
  }

  @override
  Future<CalendarData> loadCalendar({
    String? semesterLabel,
    String? termStart,
  }) {
    calendarCalls++;
    return calendarCompleter.future;
  }
}

class _ExpiredRaceSession extends AppSession {
  _ExpiredRaceSession()
    : super(
        profile: const Profile(xh: '2024001', xm: '测试同学'),
        username: '2024001',
        remember: false,
      );

  final gate = Completer<void>();
  int ensureCalls = 0;
  int closeCalls = 0;

  @override
  Future<void> ensureLoggedIn() async {
    ensureCalls++;
    await gate.future;
    throw JwxtException('SESSION_EXPIRED', '登录状态已失效，请重新登录');
  }

  @override
  void close() {
    closeCalls++;
    super.close();
  }
}

void main() {
  testWidgets('启动缓存恢复不会覆盖正在加载的新课表', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
    addTearDown(() {
      FlutterSecureStorage.setMockInitialValues({});
      LocalCipher.resetKeyCacheForTesting();
      LocalCipher.resetStorageOverridesForTesting();
    });

    const oldProfile = Profile(xh: '2024001', xm: '旧同学');
    await ProfileStore.saveIdentity(username: '2024001', profile: oldProfile);
    await CacheStore.saveSchedule(
      '2024001',
      _schedule('缓存旧课程', profile: oldProfile),
    );
    final seeded =
        FlutterSecureStoragePlatform.instance as TestFlutterSecureStoragePlatform;
    final gated = _GatedStorage(Map<String, String>.from(seeded.data));
    FlutterSecureStoragePlatform.instance = gated;

    final session = _RestoreRaceSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );

    await tester.tap(find.byTooltip('刷新').first);
    await tester.pump();
    expect(session.loadScheduleCalls, 1);

    gated.gate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final duringLoad = tester.widget<ScheduleView>(
      find.byType(ScheduleView),
    );
    expect(duringLoad.data, isNull);
    expect(duringLoad.loading, isTrue);

    session.scheduleCompleter.complete(
      _schedule('新课程', profile: const Profile(xh: '2024001', xm: '新同学')),
    );
    await tester.pumpAndSettle();
    final settled = tester.widget<ScheduleView>(find.byType(ScheduleView));
    expect(settled.loading, isFalse);
    expect(settled.data?.courses.single.name, '新课程');
  });

  testWidgets('课表加载进行中不会重复发起请求', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final session = _CountingSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('刷新').first);
    await tester.pump();
    expect(session.loadScheduleCalls, 1);
    final view = tester.widget<ScheduleView>(find.byType(ScheduleView));
    unawaited(view.onLoad(semester: '2026|3'));
    await tester.pump();
    expect(session.loadScheduleCalls, 1);

    session.scheduleCompleter.complete(
      _schedule('新课程', profile: const Profile(xh: '2024001', xm: '测试同学')),
    );
    await tester.pumpAndSettle();
    final settled = tester.widget<ScheduleView>(find.byType(ScheduleView));
    expect(settled.loading, isFalse);
    expect(settled.data?.courses.single.name, '新课程');
  });

  testWidgets('校历切换学期失败后恢复原学期并保留旧内容', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final session = _CalendarSwitchSession();
    final current = _testCurrentSemester();
    final previous = _testPreviousSemester();
    final calendarTitle = _testCalendarTitle(current);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    final scheduleView = tester.widget<ScheduleView>(
      find.byType(ScheduleView, skipOffstage: false),
    );
    unawaited(scheduleView.onLoad());
    await tester.pumpAndSettle();

    var calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    unawaited(calendarView.onRefresh());
    await tester.pumpAndSettle();
    expect(session.calendarLabels, [current.label]);
    calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    expect(calendarView.semester, current.value);
    expect(calendarView.data?.title, calendarTitle);

    unawaited(calendarView.onSemesterChanged(previous.value));
    await tester.pumpAndSettle();
    expect(session.calendarLabels.last, previous.label);
    calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    expect(calendarView.error, '校历加载失败');
    expect(calendarView.semester, current.value);
    expect(calendarView.data?.title, calendarTitle);
    expect(calendarView.loading, isFalse);

    unawaited(calendarView.onRefresh());
    await tester.pumpAndSettle();
    expect(session.calendarLabels.last, current.label);
    calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    expect(calendarView.error, isNull);
    expect(calendarView.semester, current.value);
  });

  testWidgets('校历失败回退不会覆盖课表刷新选定的新学期', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();

    final session = _CalendarRollbackRaceSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    var calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    unawaited(calendarView.onRefresh());
    await tester.pump();
    await tester.pump();
    expect(session.calendarCalls, 1);

    final scheduleView = tester.widget<ScheduleView>(
      find.byType(ScheduleView, skipOffstage: false),
    );
    unawaited(scheduleView.onLoad());
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    expect(calendarView.semester, _testCurrentSemester().value);

    session.calendarCompleter.completeError(
      JwxtException('NETWORK', '校历加载失败'),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    expect(calendarView.semester, _testCurrentSemester().value);
    expect(calendarView.error, '校历加载失败');
    expect(calendarView.data, isNull);
    expect(calendarView.loading, isFalse);
  });

  testWidgets('并发会话失效只关闭会话并跳转一次，同时清理电费绑定', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();
    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'room-token',
        projectId: 'project-1',
        projectName: '东区',
        roomId: 'room-1',
        roomNo: '1#101',
        topName: '东区',
      ),
    );

    final session = _ExpiredRaceSession();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    final scheduleView = tester.widget<ScheduleView>(
      find.byType(ScheduleView, skipOffstage: false),
    );
    final calendarView = tester.widget<CalendarView>(
      find.byType(CalendarView, skipOffstage: false),
    );
    unawaited(scheduleView.onLoad());
    unawaited(calendarView.onRefresh());
    await tester.pump();
    expect(session.ensureCalls, 2);

    session.gate.complete();
    await tester.pumpAndSettle();

    expect(session.closeCalls, 1);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    expect(await ElectricityStore.read(), isNull);
  });
}
