import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/cache_store.dart';
import 'package:yanli_campus/core/local_cipher.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/core/secure_storage.dart';
import 'package:yanli_campus/core/study_plan_store.dart';
import 'package:yanli_campus/core/update_service.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/electricity/electricity_store.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/session_store.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';
import 'package:yanli_campus/pages/login_page.dart';

class _ClosingClient extends JwxtClient {
  bool closed = false;

  @override
  void close() {
    closed = true;
  }
}

ScheduleData _emptySchedule() => ScheduleData(
  semesters: const [],
  currentSemester: null,
  days: const [],
  sections: const [],
  courses: const [],
  empty: true,
  warning: '',
  termStartDate: '',
  currentWeek: 0,
  fetchedAt: DateTime(2026, 1, 1),
);

void main() {
  testWidgets('清除本地数据会关闭会话、清理身份与设置并返回登录页', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final client = _ClosingClient();
    const profile = Profile(xh: '2024001', xm: '测试同学');
    await ProfileStore.saveIdentity(username: '2024001', profile: profile);
    await SessionStore.saveCookies({'JSESSIONID': 'test-session'});
    await StudyPlanStore.saveTargetGpa('2024001', 4.1);
    await StudyPlanStore.saveTargetGpa('2024999', 4.8);
    await CacheStore.saveSchedule('2024001', _emptySchedule());
    await CacheStore.saveSchedule('2024999', _emptySchedule());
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
    client.onCookiesChanged = (_) {};

    final session = AppSession(
      profile: profile,
      client: client,
      username: '2024001',
    );
    const updateService = UpdateService(platform: TargetPlatform.android);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session, updateService: updateService),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('清除本地数据'));
    await tester.tap(find.text('清除本地数据'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '清除'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(
      tester.widget<LoginPage>(find.byType(LoginPage)).updateService,
      same(updateService),
    );
    expect(client.closed, isTrue);
    expect(client.onCookiesChanged, isNull);
    expect(await SessionStore.readCookies(), isEmpty);
    expect(await ProfileStore.read(), isNull);
    final plan = await StudyPlanStore.read('2024001');
    expect(plan.targetGpa, 3.5);
    final otherPlan = await StudyPlanStore.read('2024999');
    expect(otherPlan.targetGpa, 3.5);
    expect(await ElectricityStore.read(), isNull);
    expect(await CacheStore.readSchedule('2024001'), isNull);
    expect(await CacheStore.readSchedule('2024999'), isNull);
  });

  testWidgets('退出登录会清理电费绑定与当前账号缓存', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LocalCipher.resetKeyCacheForTesting();
    LocalCipher.resetStorageOverridesForTesting();
    SessionStore.resetForTesting();
    addTearDown(() {
      LocalCipher.resetKeyCacheForTesting();
      LocalCipher.resetStorageOverridesForTesting();
    });

    final client = _ClosingClient();
    const profile = Profile(xh: '2024001', xm: '测试同学');
    await ProfileStore.saveIdentity(username: '2024001', profile: profile);
    await SessionStore.saveCookies({'JSESSIONID': 'test-session'});
    await CacheStore.saveSchedule('2024001', _emptySchedule());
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

    final session = AppSession(
      profile: profile,
      client: client,
      username: '2024001',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('退出登录'));
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '退出'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(client.closed, isTrue);
    expect(await ElectricityStore.read(), isNull);
    expect(await SessionStore.readCookies(), isEmpty);
    expect(await CacheStore.readSchedule('2024001'), isNull);
  });

  testWidgets('清除本地数据有部分失败时提示重试', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    SessionStore.resetForTesting();
    addTearDown(() {
      resetSecureStorageOverridesForTesting();
      SessionStore.resetForTesting();
    });

    final client = _ClosingClient();
    const profile = Profile(xh: '2024001', xm: '测试同学');
    await ProfileStore.saveIdentity(username: '2024001', profile: profile);
    await SessionStore.saveCookies({'JSESSIONID': 'test-session'});
    secureStorageDeleteOverrideForTesting = (key) async {
      if (key == 'jwxt_profile_v1') {
        throw StateError('profile delete failed');
      }
      await secureStorage.delete(key: key);
    };

    final session = AppSession(
      profile: profile,
      client: client,
      username: '2024001',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('清除本地数据'));
    await tester.tap(find.text('清除本地数据'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '清除'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(
      tester.widget<LoginPage>(find.byType(LoginPage)).notice,
      '已退出登录，但部分本地数据清除失败，请重试',
    );
    expect((await ProfileStore.read())?.username, '2024001');
    expect(await SessionStore.readCookies(), isEmpty);
  });

  testWidgets('保存开学日期失败时提示未能保存到本机', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    addTearDown(resetSecureStorageOverridesForTesting);

    const profile = Profile(xh: '2024001', xm: '测试同学');
    await ProfileStore.saveIdentity(username: '2024001', profile: profile);
    secureStorageReadOverrideForTesting = (key) async {
      if (key == 'jwxt_profile_v1') {
        throw StateError('profile read failed');
      }
      return secureStorage.read(key: key);
    };

    final session = AppSession(profile: profile, username: '2024001');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('开学第一周'));
    await tester.tap(find.text('开学第一周'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.textContaining('未能保存到本机'), findsOneWidget);
    resetSecureStorageOverridesForTesting();
    final saved = await ProfileStore.read();
    expect(saved?.username, '2024001');
    expect(saved?.termStart, isEmpty);
  });
}
