import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:pointycastle/export.dart';

import 'secure_storage.dart';

/// 安全存储暂时不可用，或已保存的主密钥格式异常。
///
/// 这种情况下不能生成新密钥覆盖原密钥，也不能删除旧密文。
class LocalCipherUnavailable implements Exception {
  const LocalCipherUnavailable(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null ? message : '$message：$cause';
}

/// 本地业务数据的 AES-256-GCM 加解密。
///
/// 主密钥只存在系统安全存储里；密文写入 SharedPreferences。
/// AAD 绑定数据类型和学号，密文被挪到别的键或别的学号下会解密失败。
class LocalCipher {
  LocalCipher._();

  static const _keyName = 'jwxt_local_master_key_v1';
  static const _version = 1;
  static const _nonceLength = 12;
  static const _tagBits = 128;

  static Future<Uint8List>? _keyFuture;

  @visibleForTesting
  static Future<String?> Function(String key)? readKeyOverrideForTesting;

  @visibleForTesting
  static Future<void> Function(String key, String value)? writeKeyOverrideForTesting;

  /// 串行初始化主密钥并缓存在内存中。
  ///
  /// Linux 没有桌面密钥环时，本地安全存储插件的写入可能被静默忽略；
  /// 同一进程内复用已生成的内存密钥，避免每次读写都换钥导致缓存失效。
  static Future<Uint8List> _loadKey() {
    final existing = _keyFuture;
    if (existing != null) return existing;
    late final Future<Uint8List> future;
    future = _loadKeyOnce().then(
      (key) => key,
      onError: (Object error, StackTrace stack) {
        // 安全存储暂时不可用时允许后续操作重试，不把失败永久缓存。
        if (identical(_keyFuture, future)) _keyFuture = null;
        Error.throwWithStackTrace(error, stack);
      },
    );
    _keyFuture = future;
    return future;
  }

  @visibleForTesting
  static void resetKeyCacheForTesting() {
    _keyFuture = null;
  }

  @visibleForTesting
  static void resetStorageOverridesForTesting() {
    readKeyOverrideForTesting = null;
    writeKeyOverrideForTesting = null;
  }

  static Future<Uint8List> _loadKeyOnce() async {
    String? stored;
    try {
      final read = readKeyOverrideForTesting;
      stored = read == null
          ? await secureStorage.read(key: _keyName)
          : await read(_keyName);
    } catch (error) {
      // 读取失败不代表密钥不存在，不能生成新密钥覆盖原有密文。
      throw LocalCipherUnavailable('无法读取本地主密钥，已保留现有缓存', error);
    }
    if (stored != null && stored.isNotEmpty) {
      try {
        final bytes = base64Decode(stored);
        if (bytes.length == 32) return bytes;
      } catch (_) {
        // 格式异常同样不能覆盖，保留原值等待排查或用户主动清除数据。
      }
      throw const LocalCipherUnavailable('本地主密钥格式异常，未覆盖原密钥');
    }

    final random = Random.secure();
    final key = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    try {
      final write = writeKeyOverrideForTesting;
      if (write == null) {
        await secureStorage.write(key: _keyName, value: base64Encode(key));
      } else {
        await write(_keyName, base64Encode(key));
      }
    } catch (error) {
      // 写入失败时仍使用本次生成的内存密钥，保证当前会话可正常加解密。
      debugPrint('保存本地主密钥失败，本次会话改用内存密钥：$error');
    }
    return key;
  }

  static Future<String> encryptString(
    String plainText, {
    required String aad,
  }) async {
    final key = await _loadKey();
    final random = Random.secure();
    final nonce = Uint8List.fromList(
      List<int>.generate(_nonceLength, (_) => random.nextInt(256)),
    );
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(
          KeyParameter(key),
          _tagBits,
          nonce,
          Uint8List.fromList(utf8.encode(aad)),
        ),
      );
    final encrypted = cipher.process(
      Uint8List.fromList(utf8.encode(plainText)),
    );
    return jsonEncode({
      'v': _version,
      'n': base64Encode(nonce),
      'd': base64Encode(encrypted),
    });
  }

  static Future<String> decryptString(
    String payload, {
    required String aad,
  }) async {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) throw const FormatException('密文格式错误');
    if (decoded['v'] != _version) throw const FormatException('密文版本不支持');
    final nonceText = decoded['n'];
    final dataText = decoded['d'];
    if (nonceText is! String || dataText is! String) {
      throw const FormatException('密文格式错误');
    }

    final nonce = base64Decode(nonceText);
    final encrypted = base64Decode(dataText);
    if (nonce.length != _nonceLength || encrypted.length <= _tagBits ~/ 8) {
      throw const FormatException('密文长度错误');
    }

    final key = await _loadKey();
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(
          KeyParameter(key),
          _tagBits,
          nonce,
          Uint8List.fromList(utf8.encode(aad)),
        ),
      );
    final plain = cipher.process(encrypted);
    return utf8.decode(plain);
  }
}
