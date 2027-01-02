import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/core/study_plan_store.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/grades_view.dart';

Future<void> _noop() async {}

void main() {
  testWidgets('成绩页展示统计、课程卡片并支持学期筛选', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GradesView(
            data: DemoData.grades(),
            loading: false,
            error: null,
            onRefresh: _noop,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('成绩'), findsOneWidget);
    expect(find.text('学业概览'), findsOneWidget);
    expect(find.text('学业规划'), findsOneWidget);
    expect(find.text('目标绩点'), findsWidgets);
    expect(find.text('数据库原理及应用'), findsOneWidget);
    expect(find.text('全部学期'), findsOneWidget);
    expect(find.text('2025-2026 第2学期'), findsOneWidget);

    await tester.ensureVisible(find.text('2025-2026 第2学期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025-2026 第2学期'));
    await tester.pumpAndSettle();

    expect(find.text('数据库原理及应用'), findsOneWidget);
    expect(find.text('线性代数D1'), findsNothing);
  });

  testWidgets('成绩页按当前学号读取学业规划设置，不继承其他账号', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await StudyPlanStore.saveTargetGpa('2024001', 4.6);
    await StudyPlanStore.saveTargetCredits('2024001', 123);
    final demo = DemoData.grades();
    final data = GradeData(
      records: demo.records,
      totalCount: demo.totalCount,
      fetchedAt: demo.fetchedAt,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GradesView(
            key: const ValueKey('user-b'),
            data: data,
            loading: false,
            error: null,
            onRefresh: _noop,
            username: '2024002',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('学业规划'));
    await tester.pumpAndSettle();
    expect(find.textContaining('毕业所需 160 学分'), findsOneWidget);
    expect(find.textContaining('毕业所需 123 学分'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GradesView(
            key: const ValueKey('user-a'),
            data: data,
            loading: false,
            error: null,
            onRefresh: _noop,
            username: '2024001',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('学业规划'));
    await tester.pumpAndSettle();
    expect(find.textContaining('毕业所需 123 学分'), findsOneWidget);
  });
}
