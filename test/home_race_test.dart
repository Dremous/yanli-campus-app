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
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';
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
}
