import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/secure_storage.dart';
import 'electricity_models.dart';

/// 电费房间绑定信息保存在系统安全存储，避免明文写入 SharedPreferences。
class ElectricityStore {
  static const _key = 'electricity_binding_v1';

  /// 清理代际：绑定请求开始时记录代际，退出登录清理后旧请求的保存会被跳过。
  static int _generation = 0;

  /// 当前清理代际，供页面在发起绑定请求前捕获。
  static int get generation => _generation;

  /// 惰性串行队列：没有待处理操作时不保留跨异步区域的 Future。
  static Future<void>? _tail;

  static Future<ElectricityBinding?> read() async {
    final raw = await readSecure(_key);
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

  /// 保存绑定。传入 [expectedGeneration] 时必须与当前代际一致，
  /// 否则说明清理操作已发生，本次保存会被跳过并返回 `false`。
  static Future<bool> save(
    ElectricityBinding binding, {
    int? expectedGeneration,
  }) {
    final generation = expectedGeneration ?? _generation;
    final payload = jsonEncode(binding.toJson());
    return _serialize(() async {
      if (generation != _generation) return false;
      await writeSecure(_key, payload);
      if (generation != _generation) return false;
      return true;
    });
  }

  static Future<void> clear() {
    final generation = ++_generation;
    return _serialize(() async {
      if (generation != _generation) return;
      await deleteSecure(_key);
    });
  }

  static Future<T> _serialize<T>(Future<T> Function() action) {
    final previous = _tail;
    final gate = Completer<void>();
    final gateFuture = gate.future;
    _tail = gateFuture;

    Future<T> run() async {
      if (previous != null) {
        try {
          await previous;
        } catch (error) {
          debugPrint('电费绑定串行队列前序任务异常：$error');
        }
      }
      try {
        return await action();
      } finally {
        if (identical(_tail, gateFuture)) _tail = null;
        if (!gate.isCompleted) gate.complete();
      }
    }

    return run();
  }
}
