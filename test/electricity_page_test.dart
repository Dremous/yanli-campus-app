import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/pages/electricity_page.dart';

void main() {
  testWidgets('演示模式显示电费不可用提示', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ElectricityPage(demo: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('空调电费'), findsOneWidget);
    expect(find.text('演示模式暂不连接电费系统'), findsOneWidget);
    expect(find.textContaining('“电费”标签'), findsOneWidget);
  });
}
