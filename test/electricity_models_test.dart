import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/electricity/electricity_client.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';

void main() {
  test('解析项目与宿舍结果', () {
    final projects = parseElectricityProjects([
      {'id': '1', 'projectName': '烟台理工学院', 'customerName': '烟台理工学院'},
    ]);
    expect(projects, hasLength(1));
    expect(projects.single.id, '1');
    expect(projects.single.name, '烟台理工学院');

    final rooms = parseElectricityRooms([
      {
        'id': '6428',
        'roomNo': '1#南-1-101',
        'projectId': 1,
        'projectName': '烟台理工学院',
        'topName': '1#宿舍南区_1#南1层',
        'account': '19.52300000',
        'remark': '{"admin":false,"coinType":"1","id":6428,"isEnabled":0,"isadmin":0,"name":"烟台理工学院","payMode":0,"projectid":1,"username":"1#南-1-101"}',
      },
    ]);
    expect(rooms.single.locationName, '1#宿舍南区_1#南1层 · 1#南-1-101');
    expect(rooms.single.balance, closeTo(19.523, 0.0001));
    expect(rooms.single.remark, contains('1#南-1-101'));
  });

  test('解析空调电表', () {
    final meters = parseElectricityMeters([
      {
        'meterID': '7953',
        'roomID': '6428',
        'roomNo': '1#南-1-101',
        'meterType': '1',
        'meterSN': '01002',
        'money': '19.52',
        'dayUse': '0.02',
        'unit': 'kW·h',
        'circuitContent': '[{"回路0":"空调"}]',
        'feeType': 0,
        'unConnect': 'false',
        'openOrClose': true,
      },
    ]);
    final meter = meters.single;
    expect(meter.meterId, '7953');
    expect(meter.balance, 19.52);
    expect(meter.dayUse, 0.02);
    expect(meter.title, '空调电费');
    expect(meter.circuitSummary, '空调');
    expect(meter.statusLabel, '正常');
    expect(meter.normal, isTrue);
    expect(meter.isWater, isFalse);
  });

  test('识别离线、欠费与水表', () {
    final meter = ElectricityMeter.fromJson(const {
      'meterID': '9001',
      'roomID': '1',
      'roomNo': '1#-101',
      'meterType': '2',
      'meterSN': 'W001',
      'money': '0',
      'dayUse': '0',
      'unit': 'm³',
      'circuitContent': '',
      'feeType': 2,
      'unConnect': 'true',
      'openOrClose': false,
    });
    expect(meter.isWater, isTrue);
    expect(meter.title, '宿舍水费');
    expect(meter.statusLabel, '离线');
    expect(meter.normal, isFalse);
  });

  test('绑定信息可持久化并还原', () {
    final binding = const ElectricityBinding(
      token: 'userweb_v1:abc+/=',
      projectId: '1',
      projectName: '烟台理工学院',
      roomId: '6428',
      roomNo: '1#南-1-101',
      topName: '1#宿舍南区_1#南1层',
    );
    final restored = ElectricityBinding.fromJson(binding.toJson());
    expect(restored.token, binding.token);
    expect(restored.roomId, '6428');
    expect(restored.locationName, binding.locationName);
  });

  test('充值金额按分换算', () {
    expect(yuanToCents('10'), 1000);
    expect(yuanToCents('10.5'), 1050);
    expect(yuanToCents('0.01'), 1);
    expect(yuanToCents('100.00'), 10000);
    expect(() => yuanToCents('0'), throwsA(isA<ElectricityException>()));
    expect(() => yuanToCents('-1'), throwsA(isA<ElectricityException>()));
    expect(() => yuanToCents('abc'), throwsA(isA<ElectricityException>()));
  });
}
