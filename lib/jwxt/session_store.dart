import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 只保存教务系统的会话 Cookie，不保存账号密码。
class SessionStore {
  SessionStore._();

  static const _cookiesKey = 'jwxt_session_cookies_v1';
  static const _storage = FlutterSecureStorage(
    // macOS 默认的数据保护 Keychain 需要 keychain-access-groups 权限；
    // 应用没有 App Group，使用旧版 Keychain，避免要求配置描述文件。
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  static Future<void> saveCookies(Map<String, String> cookies) async {
    if (cookies.isEmpty) {
      await clearCookies();
      return;
    }
    try {
      await _storage.write(key: _cookiesKey, value: jsonEncode(cookies));
    } catch (error) {
      // 安全存储不可用时不影响本次登录，只是下次需要重新登录。
      debugPrint('保存登录会话失败：$error');
    }
  }

  static Future<Map<String, String>> readCookies() async {
    try {
      final raw = await _storage.read(key: _cookiesKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final cookies = <String, String>{};
      decoded.forEach((key, value) {
        if (key is String && value is String && value.isNotEmpty) {
          cookies[key] = value;
        }
      });
      return cookies;
    } catch (error) {
      debugPrint('读取登录会话失败：$error');
      return {};
    }
  }

  static Future<void> clearCookies() async {
    try {
      await _storage.delete(key: _cookiesKey);
    } catch (error) {
      debugPrint('清除登录会话失败：$error');
    }
  }
}
