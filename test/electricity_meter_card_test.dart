import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/pages/electricity_page.dart';

const _meter = ElectricityMeter(
  meterId: '02028',
  roomId: '1#南-1-101',
  roomNo: '1#南-1-101',
  meterType: '1',
  meterSn: '02028',
  balance: 0,
  dayUse: 0,
  unit: 'kW·h',
  circuits: ['空调'],
  feeType: 2,
  offline: false,
  openOrClose: true,
);

Future<void> _pumpCard(
  WidgetTester tester,
  double logicalWidth, {
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = Size(logicalWidth * 2, 1200);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: ElectricityMeterCard(
              meter: _meter,
              paying: false,
              onRecharge: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectHorizontalCard(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  expect(find.text('充值'), findsOneWidget);
  final balance = tester.getSize(find.text('¥ 0.00'));
  expect(balance.width, greaterThan(70));
  expect(balance.height, lessThan(balance.width));
}

void main() {
  testWidgets('电表卡片在宽屏下余额保持横排', (tester) async {
    await _pumpCard(tester, 1696);
    _expectHorizontalCard(tester);
  });

  testWidgets('电表卡片在窄屏下余额保持横排', (tester) async {
    await _pumpCard(tester, 360);
    _expectHorizontalCard(tester);
  });

  testWidgets('电表卡片在大字体下不挤压余额', (tester) async {
    await _pumpCard(tester, 360, textScale: 2);
    _expectHorizontalCard(tester);
  });
}
