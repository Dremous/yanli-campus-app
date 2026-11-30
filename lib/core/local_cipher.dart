import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'secure_storage.dart';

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

  static Future<Uint8List> _loadKey() async {
    final stored = await secureStorage.read(key: _keyName);
    if (stored != null && stored.isNotEmpty) {
      try {
        final bytes = base64Decode(stored);
        if (bytes.length == 32) return bytes;
      } catch (_) {
        // 密钥损坏时重新生成，旧密文会因校验失败而被当作损坏缓存删除。
      }
    }

    final random = Random.secure();
    final key = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await secureStorage.write(key: _keyName, value: base64Encode(key));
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
