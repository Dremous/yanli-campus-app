import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/secure_storage.dart';

/// 只保存教务系统的会话 Cookie，不保存账号密码。
class SessionStore {
  SessionStore._();

  static const _cookiesKey = 'jwxt_session_cookies_v1';
  static const _loggedOutKey = 'jwxt_logged_out_v1';

  static Future<bool> saveCookies(Map<String, String> cookies) async {
    if (cookies.isEmpty) {
      return clearCookies();
    }
    return _writeCookies(cookies);
  }

  static Future<bool> _writeCookies(Map<String, String> cookies) async {
    try {
      await writeSecure(_cookiesKey, jsonEncode(cookies));
      return true;
    } catch (error) {
      // 安全存储不可用时不影响本次登录，只是下次需要重新登录。
      debugPrint('保存登录会话失败：$error');
      return false;
    }
  }

  /// 退出登录、会话失效或关闭自动登录时写入非敏感标记。
  ///
  /// 即使安全存储删除 Cookie 失败，启动时也会优先尊重该标记，
  /// 避免旧 Cookie 与保留的身份信息组合后自动登录旧账号。
  static Future<void> markLoggedOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_loggedOutKey, true);
    } catch (error) {
      debugPrint('写入退出登录标记失败：$error');
    }
  }

  static Future<void> markLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_loggedOutKey);
    } catch (error) {
      debugPrint('清除退出登录标记失败：$error');
    }
  }

  static Future<bool> wasLoggedOut() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_loggedOutKey) ?? false;
  }

  static Future<Map<String, String>> readCookies() async {
    // 安全存储读取异常向上抛出，由启动流程决定保留数据并重试。
    final raw = await readSecure(_cookiesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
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

  static Future<bool> clearCookies() {
    final generation = ++_generation;
    final task = _writeQueue.then((_) async {
      if (generation != _generation) return false;
      return _deleteCookies();
    });
    _writeQueue = task.then<void>((_) {}).catchError((Object _) {});
    return task;
  }

  static Future<bool> _deleteCookies() async {
    try {
      await deleteSecure(_cookiesKey);
      return true;
    } catch (error) {
      debugPrint('清除登录会话失败：$error');
      return false;
    }
  }
}
