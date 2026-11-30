import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 全应用共用的系统安全存储。
///
/// macOS 默认的数据保护 Keychain 需要 keychain-access-groups 权限；
/// 应用没有 App Group，使用旧版 Keychain，避免要求配置描述文件。
const secureStorage = FlutterSecureStorage(
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);
