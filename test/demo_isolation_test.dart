import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/profile_store.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/home_page.dart';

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
}
