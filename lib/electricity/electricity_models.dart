import 'dart:convert';

/// 云控水电接口中的项目（学校/校区）。
class ElectricityProject {
  const ElectricityProject({required this.id, required this.name});

  final String id;
  final String name;

  factory ElectricityProject.fromJson(Map<String, dynamic> json) {
    return ElectricityProject(
      id: _text(json['id']),
      name: _text(json['projectName']),
    );
  }
}

/// 云控水电的宿舍房间。`remark` 是换取房间令牌所需的原始绑定串。
class ElectricityRoom {
  const ElectricityRoom({
    required this.id,
    required this.roomNo,
    required this.projectId,
    required this.projectName,
    required this.topName,
    required this.account,
    required this.remark,
  });

  final String id;
  final String roomNo;
  final String projectId;
  final String projectName;
  final String topName;
  final String account;
  final String remark;

  factory ElectricityRoom.fromJson(Map<String, dynamic> json) {
    return ElectricityRoom(
      id: _text(json['id']),
      roomNo: _text(json['roomNo']),
      projectId: _text(json['projectId']),
      projectName: _text(json['projectName']),
      topName: _text(json['topName']),
      account: _text(json['account']),
      remark: _text(json['remark']),
    );
  }

  String get displayName => roomNo;

  String get locationName {
    if (topName.isEmpty) return roomNo;
    return '$topName · $roomNo';
  }

  double get balance => double.tryParse(account) ?? 0;
}

/// 一次绑定的持久化信息。令牌只保存在系统安全存储中。
class ElectricityBinding {
  const ElectricityBinding({
    required this.token,
    required this.projectId,
    required this.projectName,
    required this.roomId,
    required this.roomNo,
    required this.topName,
  });

  final String token;
  final String projectId;
  final String projectName;
  final String roomId;
  final String roomNo;
  final String topName;

  factory ElectricityBinding.fromRoom(ElectricityRoom room, String token) {
    return ElectricityBinding(
      token: token,
      projectId: room.projectId,
      projectName: room.projectName,
      roomId: room.id,
      roomNo: room.roomNo,
      topName: room.topName,
    );
  }

  factory ElectricityBinding.fromJson(Map<String, dynamic> json) {
    return ElectricityBinding(
      token: _text(json['token']),
      projectId: _text(json['projectId']),
      projectName: _text(json['projectName']),
      roomId: _text(json['roomId']),
      roomNo: _text(json['roomNo']),
      topName: _text(json['topName']),
    );
  }

  Map<String, dynamic> toJson() => {
    'token': token,
    'projectId': projectId,
    'projectName': projectName,
    'roomId': roomId,
    'roomNo': roomNo,
    'topName': topName,
  };

  String get displayName => roomNo;

  String get locationName {
    if (topName.isEmpty) return roomNo;
    return '$topName · $roomNo';
  }
}

/// 宿舍电表/水表。空调回路会在 `circuitContent` 中标记为“空调”。
class ElectricityMeter {
  const ElectricityMeter({
    required this.meterId,
    required this.roomId,
    required this.roomNo,
    required this.meterType,
    required this.meterSn,
    required this.balance,
    required this.dayUse,
    required this.unit,
    required this.circuits,
    required this.feeType,
    required this.offline,
    required this.openOrClose,
  });

  final String meterId;
  final String roomId;
  final String roomNo;
  final String meterType;
  final String meterSn;
  final double balance;
  final double dayUse;
  final String unit;
  final List<String> circuits;
  final int feeType;
  final bool offline;
  final bool openOrClose;

  factory ElectricityMeter.fromJson(Map<String, dynamic> json) {
    return ElectricityMeter(
      meterId: _text(json['meterID']),
      roomId: _text(json['roomID']),
      roomNo: _text(json['roomNo']),
      meterType: _text(json['meterType']),
      meterSn: _text(json['meterSN']),
      balance: _number(json['money']),
      dayUse: _number(json['dayUse']),
      unit: _text(json['unit']).isEmpty ? 'kW·h' : _text(json['unit']),
      circuits: _parseCircuits(json['circuitContent']),
      feeType: int.tryParse(_text(json['feeType'])) ?? 0,
      offline: _text(json['unConnect']).toLowerCase() == 'true',
      openOrClose: _text(json['openOrClose']).toLowerCase() == 'true',
    );
  }

  bool get isWater => meterType == '2';

  bool get isAirConditioner =>
      circuits.any((name) => name.contains('空调')) || circuits.isEmpty;

  String get title {
    if (isWater) return '宿舍水费';
    if (circuits.any((name) => name.contains('空调'))) return '空调电费';
    final named = circuits.where((name) => name.trim().isNotEmpty).toList();
    if (named.isNotEmpty) return named.join(' / ');
    return '宿舍电费';
  }

  String get circuitSummary {
    final named = circuits.where((name) => name.trim().isNotEmpty).toList();
    if (named.isEmpty) return isWater ? '水表' : '电表';
    return named.join(' · ');
  }

  String get statusLabel {
    if (offline) return '离线';
    if (feeType == 1) return '余额不足';
    if (feeType != 0) return '欠费';
    if (!openOrClose) return '已关闭';
    return '正常';
  }

  bool get normal => !offline && feeType == 0 && openOrClose;
}

List<ElectricityProject> parseElectricityProjects(dynamic data) {
  if (data is! List) return const [];
  return data
      .whereType<Map>()
      .map((item) => ElectricityProject.fromJson(_map(item)))
      .where((project) => project.id.isNotEmpty)
      .toList();
}

List<ElectricityRoom> parseElectricityRooms(dynamic data) {
  if (data is! List) return const [];
  return data
      .whereType<Map>()
      .map((item) => ElectricityRoom.fromJson(_map(item)))
      .where((room) => room.id.isNotEmpty && room.roomNo.isNotEmpty)
      .toList();
}

List<ElectricityMeter> parseElectricityMeters(dynamic data) {
  if (data is! List) return const [];
  return data
      .whereType<Map>()
      .map((item) => ElectricityMeter.fromJson(_map(item)))
      .where((meter) => meter.meterId.isNotEmpty)
      .toList();
}

Map<String, dynamic> _map(Map value) => value.map((k, v) => MapEntry('$k', v));

String _text(Object? value) {
  if (value == null) return '';
  if (value is num) return value.toString();
  return value.toString().trim();
}

double _number(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(_text(value)) ?? 0;
}

List<String> _parseCircuits(Object? raw) {
  if (raw is List) {
    return _circuitNames(raw);
  }
  final text = _text(raw);
  if (text.isEmpty) return const [];
  try {
    final decoded = jsonDecode(text);
    return _circuitNames(decoded);
  } on FormatException {
    return const [];
  }
}

List<String> _circuitNames(dynamic decoded) {
  if (decoded is! List) return const [];
  final names = <String>[];
  for (final item in decoded) {
    if (item is Map) {
      for (final value in item.values) {
        final name = _text(value);
        if (name.isNotEmpty && !names.contains(name)) names.add(name);
      }
    } else {
      final name = _text(item);
      if (name.isNotEmpty && !names.contains(name)) names.add(name);
    }
  }
  return names;
}
