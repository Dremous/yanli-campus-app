import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'secure_storage.dart';

/// 本机记住的登录身份与教学设置。
class LocalProfile {
  const LocalProfile({
    required this.username,
    required this.xh,
    required this.xm,
    required this.termStart,
  });

  final String username;
  final String xh;
  final String xm;
  final String termStart;

  bool get isEmpty => username.isEmpty && xh.isEmpty && xm.isEmpty;

  Profile get profile => Profile(xh: xh, xm: xm);

  Map<String, dynamic> toJson() => {
    'username': username,
    'xh': xh,
    'xm': xm,
    'term_start': termStart,
  };

  static LocalProfile? fromJson(Object? value) {
    if (value is! Map) return null;
    String read(String key) => value[key] is String ? value[key] as String : '';
    final result = LocalProfile(
      username: read('username'),
      xh: read('xh'),
      xm: read('xm'),
      termStart: read('term_start'),
    );
    return result.isEmpty ? null : result;
  }
}

/// 学号、姓名、开学日期存入系统安全存储，不再落到 SharedPreferences 明文。
class ProfileStore {
  ProfileStore._();

  static const _key = 'jwxt_profile_v1';
  static const _legacyKeys = [
    'jwxt_username',
    'jwxt_profile_xh',
    'jwxt_profile_xm',
    'jwxt_term_start',
  ];

  static Future<LocalProfile?> read() async {
    try {
      final raw = await secureStorage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final parsed = LocalProfile.fromJson(jsonDecode(raw));
        if (parsed != null) return parsed;
      }
    } catch (error) {
      debugPrint('读取本机身份失败：$error');
    }
    return _migrateLegacy();
  }

  static Future<void> saveIdentity({
    required String username,
    required Profile profile,
  }) async {
    final previous = await read();
    final termStart = previous != null && previous.username == username
        ? previous.termStart
        : '';
    await _write(
      LocalProfile(
        username: username,
        xh: profile.xh,
        xm: profile.xm,
        termStart: termStart,
      ),
    );
  }

  static Future<void> saveTermStart(String termStart) async {
    final previous = await read();
    if (previous == null) return;
    await _write(
      LocalProfile(
        username: previous.username,
        xh: previous.xh,
        xm: previous.xm,
        termStart: termStart,
      ),
    );
  }

  static Future<void> clear() async {
    try {
      await secureStorage.delete(key: _key);
    } catch (error) {
      debugPrint('清除本机身份失败：$error');
    }
    final prefs = await SharedPreferences.getInstance();
    for (final key in _legacyKeys) {
      await prefs.remove(key);
    }
  }

  static Future<LocalProfile?> _migrateLegacy() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString('jwxt_username') ?? '';
    final xh = prefs.getString('jwxt_profile_xh') ?? '';
    final xm = prefs.getString('jwxt_profile_xm') ?? '';
    final termStart = prefs.getString('jwxt_term_start') ?? '';
    if (username.isEmpty && xh.isEmpty && xm.isEmpty) return null;

    final migrated = LocalProfile(
      username: username,
      xh: xh.isNotEmpty ? xh : username,
      xm: xm,
      termStart: termStart,
    );
    final saved = await _write(migrated);
    if (saved) {
      for (final key in _legacyKeys) {
        await prefs.remove(key);
      }
    }
    return migrated;
  }

  static Future<bool> _write(LocalProfile profile) async {
    try {
      await secureStorage.write(key: _key, value: jsonEncode(profile.toJson()));
      return true;
    } catch (error) {
      debugPrint('保存本机身份失败：$error');
      return false;
    }
  }
}
