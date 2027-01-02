import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/secure_storage.dart';

/// 只保存教务系统的会话 Cookie，不保存账号密码。
class SessionStore {
  SessionStore._();

  static const _cookiesKey = 'jwxt_session_cookies_v1';

  static Future<void> saveCookies(Map<String, String> cookies) async {
    if (cookies.isEmpty) {
      await clearCookies();
      return;
    }
    await _writeCookies(cookies);
  }

  static Future<void> _writeCookies(Map<String, String> cookies) async {
    try {
      await secureStorage.write(key: _cookiesKey, value: jsonEncode(cookies));
    } catch (error) {
      // 安全存储不可用时不影响本次登录，只是下次需要重新登录。
      debugPrint('保存登录会话失败：$error');
    }
  }

  static Future<Map<String, String>> readCookies() async {
    try {
      final raw = await secureStorage.read(key: _cookiesKey);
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

  static Future<void> _writeQueue = Future<void>.value();
  static int _generation = 0;

  @visibleForTesting
  static void resetForTesting() {
    _writeQueue = Future<void>.value();
    _generation = 0;
  }

  /// 串行写回轮换后的 Cookie，避免并发响应互相覆盖。
  static void saveCookiesLater(Map<String, String> cookies) {
    final snapshot = Map<String, String>.from(cookies);
    final generation = _generation;
    _writeQueue = _writeQueue.then((_) async {
      if (generation != _generation) return;
      if (snapshot.isEmpty) {
        // 不能在这里调用 clearCookies()：它会继续挂到当前 _writeQueue 上，
        // 形成等待自身的死循环。空快照只需清空存储，并保留后续快照的写入顺序。
        await _deleteCookies();
        return;
      }
      await _writeCookies(snapshot);
    }).catchError((Object _) {});
  }

  static Future<void> clearCookies() {
    final generation = ++_generation;
    final task = _writeQueue.then((_) async {
      if (generation != _generation) return;
      await _deleteCookies();
    });
    _writeQueue = task.catchError((Object _) {});
    return task;
  }

  static Future<void> _deleteCookies() async {
    try {
      await secureStorage.delete(key: _cookiesKey);
    } catch (error) {
      debugPrint('清除登录会话失败：$error');
    }
  }
}
