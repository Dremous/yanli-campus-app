import 'dart:convert';

import '../core/secure_storage.dart';
import 'electricity_models.dart';

/// 电费房间绑定信息保存在系统安全存储，避免明文写入 SharedPreferences。
class ElectricityStore {
  static const _key = 'electricity_binding_v1';

  static Future<ElectricityBinding?> read() async {
    final raw = await secureStorage.read(key: _key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final binding = ElectricityBinding.fromJson(
        decoded.map((key, value) => MapEntry('$key', value)),
      );
      if (binding.token.isEmpty || binding.roomId.isEmpty) return null;
      return binding;
    } on FormatException {
      return null;
    }
  }

  static Future<void> save(ElectricityBinding binding) {
    return secureStorage.write(key: _key, value: jsonEncode(binding.toJson()));
  }

  static Future<void> clear() => secureStorage.delete(key: _key);
}
