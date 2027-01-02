import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/core/study_plan_store.dart';
import 'package:yanli_campus/core/update_service.dart';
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
    await StudyPlanStore.saveTargetGpa(4.1);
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
    final plan = await StudyPlanStore.read();
    expect(plan.targetGpa, 3.5);
  });
}
