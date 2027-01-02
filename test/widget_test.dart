import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/app_version.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/core/secure_storage.dart';
import 'package:yanli_campus/core/update_service.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/electricity/electricity_store.dart';
import 'package:yanli_campus/jwxt/session_store.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';
import 'package:yanli_campus/pages/login_page.dart';
import 'package:yanli_campus/pages/personal_info_page.dart';

void main() {
  testWidgets('启动进入登录页', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const YanliCampusApp());
    await tester.pumpAndSettle();
    expect(find.text('烟理校园'), findsOneWidget);
    expect(find.text('登录教务系统'), findsOneWidget);
    expect(find.text('自动登录'), findsOneWidget);
  });

  testWidgets('没有可恢复会话时清理遗留的电费绑定', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'stale-room-token',
        projectId: 'project-1',
        projectName: '东区',
        roomId: 'room-1',
        roomNo: '1#101',
        topName: '东区',
      ),
    );

    await tester.pumpWidget(const YanliCampusApp());
    await tester.pumpAndSettle();

    expect(find.text('登录教务系统'), findsOneWidget);
    expect(await ElectricityStore.read(), isNull);
  });

  testWidgets('安全存储读取失败时保留会话与电费绑定并支持重试', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    addTearDown(resetSecureStorageOverridesForTesting);
    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '测试同学'),
    );
    await SessionStore.saveCookies({'JSESSIONID': 'keep-session'});
    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'keep-room-token',
        projectId: 'project-1',
        projectName: '东区',
        roomId: 'room-1',
        roomNo: '1#101',
        topName: '东区',
      ),
    );

    secureStorageReadOverrideForTesting = (key) async {
      if (key == 'jwxt_profile_v1') {
        throw StateError('keychain locked');
      }
      return secureStorage.read(key: key);
    };

    await tester.pumpWidget(const YanliCampusApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('本地登录信息失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(await SessionStore.readCookies(), {'JSESSIONID': 'keep-session'});
    expect((await ElectricityStore.read())?.token, 'keep-room-token');

    secureStorageReadOverrideForTesting = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('课表'), findsWidgets);
    expect((await ProfileStore.read())?.username, '2024001');
    expect((await ElectricityStore.read())?.token, 'keep-room-token');
  });

  testWidgets('退出登录删除 Cookie 失败后重启仍停留在登录页', (tester) async {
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
      profile: const Profile(xh: '2024001', xm: '测试同学'),
    );
    await SessionStore.saveCookies({'JSESSIONID': 'stale-session'});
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

    await tester.pumpWidget(
      const YanliCampusApp(key: ValueKey('before-logout')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    secureStorageDeleteOverrideForTesting = (key) async {
      if (key == 'jwxt_session_cookies_v1') {
        throw StateError('cookie delete failed');
      }
      await secureStorage.delete(key: key);
    };

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('退出登录'));
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '退出'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(await SessionStore.wasLoggedOut(), isTrue);
    expect(await SessionStore.readCookies(), {'JSESSIONID': 'stale-session'});

    await tester.pumpWidget(
      const YanliCampusApp(key: ValueKey('after-logout')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    expect(await ElectricityStore.read(), isNull);
  });

  testWidgets('有本地会话时直接进入主页，不等待网络', (tester) async {
    SharedPreferences.setMockInitialValues({
      'jwxt_username': 'test-user',
      'jwxt_profile_xh': 'test-user',
      'jwxt_profile_xm': '测试同学',
      'jwxt_term_start': '2026-08-31',
    });
    FlutterSecureStorage.setMockInitialValues({});
    await SessionStore.saveCookies({'JSESSIONID': 'test-session'});

    await tester.pumpWidget(const YanliCampusApp());
    await tester.pumpAndSettle();

    expect(find.text('课表'), findsWidgets);
    expect(find.text('还没有课表数据'), findsOneWidget);
    expect(find.text('登录教务系统'), findsNothing);
  });

  testWidgets('演示模式五个主标签，可懒加载成绩与电费页', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final session = AppSession(profile: DemoData.profile, demo: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    expect(find.text('课表'), findsWidgets);

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();

    expect(find.text('学业概览'), findsOneWidget);
    expect(find.text('数据库原理及应用'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bolt_outlined));
    await tester.pumpAndSettle();

    expect(find.text('空调电费'), findsOneWidget);
    expect(find.text('演示模式暂不连接电费系统'), findsOneWidget);
  });

  testWidgets('个人信息页展示账号、学期与隐私状态', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: PersonalInfoPage(
          profile: DemoData.profile,
          username: '演示账号',
          demo: true,
          termStart: '2026-08-31',
          currentWeek: 11,
          schedule: DemoData.schedule(),
          calendar: DemoData.calendar(),
          grades: DemoData.grades(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('个人信息'), findsOneWidget);
    expect(find.text('演示同学'), findsWidgets);
    expect(find.text('第 11 周'), findsOneWidget);
    expect(find.text('AES-256-GCM 加密缓存'), findsOneWidget);
    expect(find.textContaining('演示数据 · 不写入缓存'), findsWidgets);
    expect(find.text('信息工程学院'), findsOneWidget);
    expect(find.text('计算机科学与技术'), findsOneWidget);
    expect(find.text('已获学分'), findsOneWidget);
    expect(find.text('本学期课程'), findsOneWidget);
  });

  testWidgets('设置页展示版本与检查更新入口', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = AppSession(profile: DemoData.profile, demo: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(
          session: session,
          updateService: const UpdateService(platform: TargetPlatform.android),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text(appVersion), findsOneWidget);
  });

  testWidgets('退出登录只弹出一次确认框并返回登录页', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();

    final session = AppSession(profile: DemoData.profile, demo: true);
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
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '退出'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
  });
}
