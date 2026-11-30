import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/app.dart';
import 'package:yanli_campus/app_session.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/pages/home_page.dart';

void main() {
  testWidgets('启动进入登录页', (tester) async {
    await tester.pumpWidget(const YanliCampusApp());
    expect(find.text('烟理校园'), findsOneWidget);
    expect(find.text('登录教务系统'), findsOneWidget);
  });

  testWidgets('演示模式四个主标签，可懒加载成绩页', (tester) async {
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

    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('课表'), findsWidgets);

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();

    expect(find.text('学业概览'), findsOneWidget);
    expect(find.text('数据库原理及应用'), findsOneWidget);
  });
}
