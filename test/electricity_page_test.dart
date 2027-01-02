import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/core/secure_storage.dart';
import 'package:yanli_campus/electricity/electricity_client.dart';
import 'package:yanli_campus/electricity/electricity_models.dart';
import 'package:yanli_campus/electricity/electricity_store.dart';
import 'package:yanli_campus/pages/electricity_page.dart';

class _FakeElectricityClient extends ElectricityClient {
  final oldMeters = Completer<List<ElectricityMeter>>();

  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    return const [ElectricityProject(id: 'p1', name: '项目一')];
  }

  @override
  Future<List<ElectricityRoom>> searchRooms({
    required String roomNo,
    required String projectId,
  }) async {
    return [
      ElectricityRoom(
        id: 'r-new',
        roomNo: roomNo,
        projectId: projectId,
        projectName: '项目一',
        topName: '东区',
        account: '0',
        remark: 'remark-new',
      ),
    ];
  }

  @override
  Future<String> createRoomToken(ElectricityRoom room) async => 'new-token';

  @override
  Future<List<ElectricityMeter>> loadMeters(String token) {
    if (token == 'old-token') return oldMeters.future;
    return Future.value([
      _meter(
        meterId: 'm-new',
        roomId: 'r-new',
        roomNo: '2#北-2-202',
        balance: 99,
      ),
    ]);
  }
}

ElectricityMeter _meter({
  required String meterId,
  required String roomId,
  required String roomNo,
  required double balance,
}) {
  return ElectricityMeter(
    meterId: meterId,
    roomId: roomId,
    roomNo: roomNo,
    meterType: '1',
    meterSn: 'SN-$meterId',
    balance: balance,
    dayUse: 0,
    unit: 'kW·h',
    circuits: const ['空调'],
    feeType: 0,
    offline: false,
    openOrClose: true,
  );
}

ElectricityRoom _room({required String id, required String roomNo}) {
  return ElectricityRoom(
    id: id,
    roomNo: roomNo,
    projectId: 'p1',
    projectName: '项目一',
    topName: '东区',
    account: '0',
    remark: 'remark-$id',
  );
}

class _RacingSearchClient extends ElectricityClient {
  final pending = <String, Completer<List<ElectricityRoom>>>{};

  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    return const [ElectricityProject(id: 'p1', name: '项目一')];
  }

  @override
  Future<List<ElectricityRoom>> searchRooms({
    required String roomNo,
    required String projectId,
  }) {
    final completer = Completer<List<ElectricityRoom>>();
    pending[roomNo] = completer;
    return completer.future;
  }
}

class _ThrowingProjectsClient extends ElectricityClient {
  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    throw StateError('unexpected');
  }
}

class _PendingBindClient extends ElectricityClient {
  final tokenGate = Completer<String>();

  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    return const [ElectricityProject(id: 'p1', name: '项目一')];
  }

  @override
  Future<List<ElectricityRoom>> searchRooms({
    required String roomNo,
    required String projectId,
  }) async {
    return [_room(id: 'r1', roomNo: roomNo)];
  }

  @override
  Future<String> createRoomToken(ElectricityRoom room) => tokenGate.future;
}

class _ChangingProjectsClient extends ElectricityClient {
  int projectCalls = 0;
  String? lastSearchProjectId;

  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    projectCalls++;
    if (projectCalls == 1) {
      return const [ElectricityProject(id: 'p1', name: '项目一')];
    }
    return const [ElectricityProject(id: 'p2', name: '项目二')];
  }

  @override
  Future<List<ElectricityRoom>> searchRooms({
    required String roomNo,
    required String projectId,
  }) async {
    lastSearchProjectId = projectId;
    return [
      ElectricityRoom(
        id: 'r-$projectId',
        roomNo: roomNo,
        projectId: projectId,
        projectName: projectId == 'p1' ? '项目一' : '项目二',
        topName: '东区',
        account: '0',
        remark: 'remark-$projectId',
      ),
    ];
  }

  @override
  Future<String> createRoomToken(ElectricityRoom room) async =>
      'token-${room.projectId}';

  @override
  Future<List<ElectricityMeter>> loadMeters(String token) async {
    return [
      _meter(
        meterId: 'm-$token',
        roomId: 'r',
        roomNo: '1#南-1-101',
        balance: 10,
      ),
    ];
  }
}

class _StaticMeterClient extends ElectricityClient {
  @override
  void close() {}

  @override
  Future<List<ElectricityMeter>> loadMeters(String token) async {
    return [
      _meter(
        meterId: 'm-1',
        roomId: 'r-1',
        roomNo: '1#南-1-101',
        balance: 10,
      ),
    ];
  }
}

class _RestoreRetryClient extends ElectricityClient {
  int projectCalls = 0;

  @override
  void close() {}

  @override
  Future<List<ElectricityProject>> searchProjects() async {
    projectCalls++;
    return const [ElectricityProject(id: 'p1', name: '项目一')];
  }

  @override
  Future<List<ElectricityMeter>> loadMeters(String token) async {
    return [
      _meter(
        meterId: 'm-1',
        roomId: 'r-1',
        roomNo: '1#南-1-101',
        balance: 10,
      ),
    ];
  }
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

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

  testWidgets('更换并重新绑定宿舍后丢弃旧的余额请求结果', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'old-token',
        projectId: 'p1',
        projectName: '项目一',
        roomId: 'r-old',
        roomNo: '1#南-1-101',
        topName: '东区',
      ),
    );
    final fake = _FakeElectricityClient();

    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: fake)),
    );
    await _pumpFrames(tester);
    expect(find.text('1#南-1-101'), findsWidgets);

    await tester.tap(find.text('更换宿舍').first);
    await _pumpFrames(tester);
    await tester.tap(find.text('重新绑定'));
    await _pumpFrames(tester);
    expect(find.text('绑定宿舍'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2#北-2-202');
    await tester.tap(find.text('查找宿舍'));
    await _pumpFrames(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('2#北-2-202'),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('¥ 99.00'), findsWidgets);

    fake.oldMeters.complete([
      _meter(
        meterId: 'm-old',
        roomId: 'r-old',
        roomNo: '1#南-1-101',
        balance: 12.34,
      ),
    ]);
    await _pumpFrames(tester);

    expect(find.text('¥ 99.00'), findsWidgets);
    expect(find.text('¥ 12.34'), findsNothing);
  });

  testWidgets('连续查找宿舍时较早请求的迟到结果不会覆盖新结果', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final fake = _RacingSearchClient();
    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: fake)),
    );
    await _pumpFrames(tester);

    await tester.enterText(find.byType(TextField), '1#南-1-101');
    await tester.tap(find.text('查找宿舍'));
    await _pumpFrames(tester);
    expect(fake.pending.keys, contains('1#南-1-101'));

    await tester.enterText(find.byType(TextField), '2#北-2-202');
    final field = tester.widget<TextField>(find.byType(TextField));
    field.onSubmitted?.call('2#北-2-202');
    await tester.pump();
    expect(fake.pending.keys, contains('2#北-2-202'));

    fake.pending['2#北-2-202']!.complete([
      _room(id: 'r-new', roomNo: '2#北-2-202'),
    ]);
    await _pumpFrames(tester);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('2#北-2-202'),
      ),
      findsOneWidget,
    );

    fake.pending['1#南-1-101']!.complete([
      _room(id: 'r-old', roomNo: '1#南-1-101'),
    ]);
    await _pumpFrames(tester);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('2#北-2-202'),
      ),
      findsOneWidget,
    );
    expect(find.text('1#南-1-101'), findsNothing);
  });

  testWidgets('加载项目出现非预期异常时恢复状态并显示错误', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: _ThrowingProjectsClient())),
    );
    await _pumpFrames(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('加载项目失败'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('清理绑定后旧绑定请求不会重新写回电费绑定', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    final fake = _PendingBindClient();
    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: fake)),
    );
    await _pumpFrames(tester);
    await tester.enterText(find.byType(TextField), '1#南-1-101');
    await tester.tap(find.text('查找宿舍'));
    await _pumpFrames(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('1#南-1-101'),
      ),
    );
    await _pumpFrames(tester);

    await ElectricityStore.clear();
    fake.tokenGate.complete('stale-token');
    await _pumpFrames(tester);

    expect(await ElectricityStore.read(), isNull);
    expect(find.text('绑定宿舍'), findsOneWidget);
  });

  testWidgets('清除绑定失败时保留绑定并显示错误', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    addTearDown(resetSecureStorageOverridesForTesting);
    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'token-1',
        projectId: 'p1',
        projectName: '项目一',
        roomId: 'r-1',
        roomNo: '1#南-1-101',
        topName: '东区',
      ),
    );
    secureStorageDeleteOverrideForTesting = (_) async {
      throw StateError('delete failed');
    };

    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: _StaticMeterClient())),
    );
    await _pumpFrames(tester);
    expect(find.text('¥ 10.00'), findsWidgets);

    await tester.tap(find.text('更换宿舍').first);
    await _pumpFrames(tester);
    await tester.tap(find.text('重新绑定'));
    await _pumpFrames(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('清除电费绑定失败'), findsOneWidget);
    expect((await ElectricityStore.read())?.token, 'token-1');
  });

  testWidgets('重新加载项目后旧项目不存在时回退到新列表首项', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});

    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'old-token',
        projectId: 'p1',
        projectName: '项目一',
        roomId: 'r-old',
        roomNo: '1#南-1-101',
        topName: '东区',
      ),
    );
    final fake = _ChangingProjectsClient();
    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: fake)),
    );
    await _pumpFrames(tester);

    await tester.tap(find.text('更换宿舍').first);
    await _pumpFrames(tester);
    await tester.tap(find.text('重新绑定'));
    await _pumpFrames(tester);
    expect(fake.projectCalls, 1);
    expect(find.text('项目一'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1#南-1-101');
    await tester.tap(find.text('查找宿舍'));
    await _pumpFrames(tester);
    expect(fake.lastSearchProjectId, 'p1');
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('1#南-1-101'),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('更换宿舍'), findsWidgets);

    await tester.tap(find.text('更换宿舍').first);
    await _pumpFrames(tester);
    await tester.tap(find.text('重新绑定'));
    await _pumpFrames(tester);

    expect(fake.projectCalls, 2);
    expect(tester.takeException(), isNull);
    expect(find.text('项目二'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2#北-2-202');
    await tester.tap(find.text('查找宿舍'));
    await _pumpFrames(tester);
    expect(fake.lastSearchProjectId, 'p2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('电费绑定读取失败后重试会重新读取绑定而不是加载项目', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    resetSecureStorageOverridesForTesting();
    addTearDown(resetSecureStorageOverridesForTesting);

    await ElectricityStore.save(
      const ElectricityBinding(
        token: 'old-token',
        projectId: 'p1',
        projectName: '项目一',
        roomId: 'r-old',
        roomNo: '1#南-1-101',
        topName: '东区',
      ),
    );
    secureStorageReadOverrideForTesting = (key) async {
      if (key == 'electricity_binding_v1') {
        throw StateError('read failed');
      }
      return secureStorage.read(key: key);
    };
    final fake = _RestoreRetryClient();
    await tester.pumpWidget(
      MaterialApp(home: ElectricityPage(client: fake)),
    );
    await _pumpFrames(tester);

    expect(find.text('绑定宿舍'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    secureStorageReadOverrideForTesting = null;
    await tester.tap(find.text('重试'));
    await _pumpFrames(tester);

    expect(fake.projectCalls, 0);
    expect(find.text('绑定宿舍'), findsNothing);
    expect(find.text('1#南-1-101'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
