import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/update_service.dart';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/models/models.dart';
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
}
