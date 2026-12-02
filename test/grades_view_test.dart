import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/models/demo_data.dart';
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
}
