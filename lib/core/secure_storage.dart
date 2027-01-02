import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 全应用共用的系统安全存储。
///
/// macOS 默认的数据保护 Keychain 需要 keychain-access-groups 权限；
/// 应用没有 App Group，使用旧版 Keychain，避免要求配置描述文件。
const secureStorage = FlutterSecureStorage(
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);

/// 读取系统安全存储失败，与“键不存在”或“内容为空”区分开。
class SecureStorageReadException implements Exception {
  const SecureStorageReadException(this.key, this.cause);

  final String key;
  final Object cause;

  @override
  String toString() => '读取系统安全存储失败：$cause';
}

@visibleForTesting
Future<String?> Function(String key)? secureStorageReadOverrideForTesting;

@visibleForTesting
Future<void> Function(String key, String value)?
secureStorageWriteOverrideForTesting;

@visibleForTesting
Future<void> Function(String key)? secureStorageDeleteOverrideForTesting;

Future<String?> readSecure(String key) async {
  try {
    final read = secureStorageReadOverrideForTesting;
    if (read != null) return await read(key);
    return await secureStorage.read(key: key);
  } on SecureStorageReadException {
    rethrow;
  } catch (error) {
    throw SecureStorageReadException(key, error);
  }
}

Future<void> writeSecure(String key, String value) async {
  final write = secureStorageWriteOverrideForTesting;
  if (write != null) {
    await write(key, value);
    return;
  }
  await secureStorage.write(key: key, value: value);
}

Future<void> deleteSecure(String key) async {
  final delete = secureStorageDeleteOverrideForTesting;
  if (delete != null) {
    await delete(key);
    return;
  }
  await secureStorage.delete(key: key);
}

@visibleForTesting
void resetSecureStorageOverridesForTesting() {
  secureStorageReadOverrideForTesting = null;
  secureStorageWriteOverrideForTesting = null;
  secureStorageDeleteOverrideForTesting = null;
}
