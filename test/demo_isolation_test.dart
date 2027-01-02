import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/cache_store.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/core/study_plan_store.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/electricity/electricity_store.dart';
import 'package:yanli_campus/jwxt/session_store.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';
import 'package:yanli_campus/pages/login_page.dart';

ScheduleData _cachedSchedule() => ScheduleData(
  semesters: const [],
  currentSemester: null,
  days: const [],
  sections: const [],
  courses: const [],
  empty: true,
  warning: '',
  termStartDate: '',
  currentWeek: 0,
  fetchedAt: DateTime(2027, 1, 2),
);

void main() {
  testWidgets('演示模式刷新课表与设置开学日期不覆盖真实身份', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    const realProfile = Profile(xh: '2024001', xm: '真实同学');
    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: realProfile,
    );
    await ProfileStore.saveTermStart('2026-09-07');

    final session = AppSession(profile: DemoData.profile, demo: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('刷新').first);
    await tester.pumpAndSettle();
    var saved = await ProfileStore.read();
    expect(saved, isNotNull);
    expect(saved!.username, '2024001');
    expect(saved.xm, '真实同学');
    expect(saved.termStart, '2026-09-07');

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('开学第一周'));
    await tester.tap(find.text('开学第一周'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    saved = await ProfileStore.read();
    expect(saved, isNotNull);
    expect(saved!.username, '2024001');
    expect(saved.xm, '真实同学');
    expect(saved.termStart, '2026-09-07');

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().where((key) => key.contains('jwxt_cache')),
      isEmpty,
    );
  });

  testWidgets('演示模式修改学业规划不会写入真实设置', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    await StudyPlanStore.saveTargetGpa('2024001', 4.2);
    await StudyPlanStore.saveTargetCredits('2024001', 123);
    await StudyPlanStore.saveCreditsManual('2024001', true);

    final session = AppSession(profile: DemoData.profile, demo: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: HomePage(session: session),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();
    expect(find.textContaining('毕业所需 160 学分'), findsOneWidget);

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '4.4');
    await tester.pump();
    var plan = await StudyPlanStore.read('2024001');
    expect(plan.targetGpa, 4.2);
    expect(plan.targetCredits, 123);
    expect(plan.creditsManual, isTrue);

    await tester.ensureVisible(find.byTooltip('修改毕业所需总学分'));
    await tester.tap(find.byTooltip('修改毕业所需总学分'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '150',
    );
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    plan = await StudyPlanStore.read('2024001');
    expect(plan.targetGpa, 4.2);
    expect(plan.targetCredits, 123);
    expect(plan.creditsManual, isTrue);
  });

  testWidgets('演示模式隐藏清除本地数据入口，不会删除真实账号数据', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '真实同学'),
    );
    await ProfileStore.saveTermStart('2026-09-07');
    await StudyPlanStore.saveTargetGpa('2024001', 4.2);
    await StudyPlanStore.saveTargetCredits('2024001', 123);
    await StudyPlanStore.saveCreditsManual('2024001', true);
    await CacheStore.saveSchedule('2024001', _cachedSchedule());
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
    expect(find.text('清除本地数据'), findsNothing);
    expect(find.text('开学第一周'), findsOneWidget);

    final saved = await ProfileStore.read();
    expect(saved, isNotNull);
    expect(saved!.username, '2024001');
    expect(saved.xm, '真实同学');
    expect(saved.termStart, '2026-09-07');
    final plan = await StudyPlanStore.read('2024001');
    expect(plan.targetGpa, 4.2);
    expect(plan.targetCredits, 123);
    expect(plan.creditsManual, isTrue);
    expect(await CacheStore.readSchedule('2024001'), isNotNull);
    expect((await ElectricityStore.read())?.token, 'room-token');
  });

  testWidgets('演示模式退出登录不会清除真实账号的电费绑定与会话', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    SessionStore.resetForTesting();

    await ProfileStore.saveIdentity(
      username: '2024001',
      profile: const Profile(xh: '2024001', xm: '真实同学'),
    );
    await SessionStore.saveCookies({'JSESSIONID': 'real-session'});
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
    await tester.tap(find.widgetWithText(FilledButton, '退出'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect((await ElectricityStore.read())?.token, 'room-token');
    expect(await SessionStore.readCookies(), isNotEmpty);
    expect((await ProfileStore.read())?.username, '2024001');
  });
}
