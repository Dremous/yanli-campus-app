import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/cache_store.dart';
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

class _FakeJwxtClient extends JwxtClient {
  bool closed = false;

  @override
  Future<Profile> login(String username, String password) async {
    importCookies({'JSESSIONID': 'fake-session'});
    return Profile(xh: username, xm: '测试同学');
  }

  @override
  void close() {
    closed = true;
  }
}

class _FakeReleaseClient extends GithubReleaseClient {
  int calls = 0;

  @override
  Future<AppRelease> fetchLatestRelease() async {
    calls++;
    return const AppRelease(
      tagName: 'v1.0.0',
      version: '1.0.0',
      htmlUrl: 'https://github.com/Dremous/yanli-campus-app/releases/tag/v1.0.0',
      body: '',
      publishedAt: null,
      assets: [],
    );
  }
}

void main() {
  testWidgets('手动登录后设置页仍可检查更新', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final loginClient = _FakeJwxtClient();
    final releaseClient = _FakeReleaseClient();
    final updateService = UpdateService(
      client: releaseClient,
      cdnClient: releaseClient,
      platform: TargetPlatform.android,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(
          updateService: updateService,
          clientFactory: () => loginClient,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2024001');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.text('课表'), findsWidgets);
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(find.text('检查更新'), findsOneWidget);

    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(releaseClient.calls, greaterThan(0));
    expect(find.text('已是最新版本'), findsWidgets);
  });

  testWidgets('取消自动登录后不保存身份与 Cookie', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(clientFactory: () => _FakeJwxtClient()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2024001');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.text('自动登录'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.widget<HomePage>(find.byType(HomePage)).session.remember, isFalse);
    expect(await ProfileStore.read(), isNull);
    expect(await SessionStore.readCookies(), isEmpty);
  });

  testWidgets('取消自动登录会清理此前保存的身份与业务缓存', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();

    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '旧同学'),
    );
    await ProfileStore.saveTermStart('2026-09-07');
    await SessionStore.saveCookies({'JSESSIONID': 'old-session'});
    await StudyPlanStore.saveTargetGpa('2024001', 4.4);
    await StudyPlanStore.saveTargetCredits('2024999', 130);
    await CacheStore.saveGrades(
      '2024001',
      GradeData(
        records: const [],
        totalCount: 0,
        fetchedAt: DateTime(2027, 1, 2),
      ),
    );
    await CacheStore.saveGrades(
      '2024999',
      GradeData(
        records: const [],
        totalCount: 0,
        fetchedAt: DateTime(2027, 1, 2),
      ),
    );
    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'old-room-token',
        projectId: 'project-1',
        projectName: '东区',
        roomId: 'room-1',
        roomNo: '1#101',
        topName: '东区',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(clientFactory: () => _FakeJwxtClient()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2024002');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.text('自动登录'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(await ProfileStore.read(), isNull);
    expect(await SessionStore.readCookies(), isEmpty);
    expect(await CacheStore.readGrades('2024001'), isNull);
    expect(await CacheStore.readGrades('2024999'), isNull);
    expect(await ElectricityStore.read(), isNull);
    expect((await StudyPlanStore.read('2024001')).targetGpa, 3.5);
    expect((await StudyPlanStore.read('2024999')).targetCredits, 160);
  });

  testWidgets('取消自动登录清理失败时进入主页并提示重试', (tester) async {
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

    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '旧同学'),
    );
    await SessionStore.saveCookies({'JSESSIONID': 'old-session'});
    secureStorageDeleteOverrideForTesting = (key) async {
      if (key == 'jwxt_profile_v1') {
        throw StateError('profile delete failed');
      }
      await secureStorage.delete(key: key);
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(clientFactory: () => _FakeJwxtClient()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '2024002');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.text('自动登录'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.textContaining('部分本地数据清理失败'), findsOneWidget);
    expect((await ProfileStore.read())?.username, '2024001');
    expect(await SessionStore.readCookies(), isEmpty);
  });

  testWidgets('开启自动登录且保存成功后清除退出标记', (tester) async {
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
    await SessionStore.markLoggedOut();
    expect(await SessionStore.wasLoggedOut(), isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(clientFactory: () => _FakeJwxtClient()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '2024001');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(await SessionStore.wasLoggedOut(), isFalse);
    expect(await SessionStore.readCookies(), isNotEmpty);
    expect((await ProfileStore.read())?.username, '2024001');
  });

  testWidgets('开启自动登录但保存 Cookie 失败时保留退出标记并阻止重启自动登录', (
    tester,
  ) async {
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

    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '旧同学'),
    );
    await SessionStore.saveCookies({'JSESSIONID': 'old-session'});
    await SessionStore.markLoggedOut();
    secureStorageWriteOverrideForTesting = (key, value) async {
      if (key == 'jwxt_session_cookies_v1') {
        throw StateError('cookie write failed');
      }
      await secureStorage.write(key: key, value: value);
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LoginPage(clientFactory: () => _FakeJwxtClient()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '2024002');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(await SessionStore.wasLoggedOut(), isTrue);
    expect(await SessionStore.readCookies(), {'JSESSIONID': 'old-session'});

    await tester.pumpWidget(
      const YanliCampusApp(key: ValueKey('restart-after-save-fail')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });
}
