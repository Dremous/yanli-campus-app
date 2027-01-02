import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/calendar_view.dart';

void main() {
  testWidgets('校历行列长度不一致时按列数补齐并可正常渲染', (tester) async {
    final data = CalendarData(
      kind: CalendarKind.table,
      title: '行列不一致校历',
      columns: const ['周次', '日期', '备注'],
      rows: const [
        ['1', '08-31', '开学'],
        ['2'],
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            data: data,
            loading: false,
            error: null,
            termStart: '',
            currentWeek: 1,
            onRefresh: () async {},
            semesters: const [],
            onSemesterChanged: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('08-31'), findsOneWidget);
    expect(find.text('开学'), findsOneWidget);
  });

  testWidgets('空列表格显示占位内容，不构建空 DataTable', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarView(
            data: const CalendarData(
              kind: CalendarKind.table,
              title: '空表校历',
              columns: [],
              rows: [],
            ),
            loading: false,
            error: null,
            termStart: '',
            currentWeek: 0,
            onRefresh: () async {},
            semesters: const [],
            onSemesterChanged: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('空表校历'), findsOneWidget);
  });
}
