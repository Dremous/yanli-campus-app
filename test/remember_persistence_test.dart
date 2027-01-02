import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/cache_store.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';

class _FakeSession extends AppSession {
  _FakeSession({
    required super.profile,
    required super.username,
    required super.remember,
  });

  @override
  Future<void> ensureLoggedIn() async {}

  @override
  Future<ScheduleData> loadSchedule({String? semester}) async {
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
    return const CalendarData(
      kind: CalendarKind.table,
      title: '2026-2027学年第一学期教学周历',
      columns: ['周次', '周一'],
      rows: [
        ['第1周', '08/31'],
      ],
      termStartDate: '2026-08-31',
    );
  }

  @override
  Future<GradeData> loadGrades() async {
    return GradeData(
      records: const [],
      totalCount: 0,
      fetchedAt: DateTime(2027, 1, 2),
    );
  }
}

void main() {
  testWidgets('关闭自动登录时刷新不写入身份与业务缓存', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final session = _FakeSession(
      profile: const Profile(xh: '2024001', xm: '测试同学'),
      username: '2024001',
      remember: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('刷新').first);
    await tester.pumpAndSettle();
    expect(await CacheStore.readSchedule('2024001'), isNull);
    expect(await ProfileStore.read(), isNull);

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();
    expect(await CacheStore.readGrades('2024001'), isNull);

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('刷新').first);
    await tester.pumpAndSettle();
    expect(await CacheStore.readCalendar('2024001'), isNull);
  });
}
