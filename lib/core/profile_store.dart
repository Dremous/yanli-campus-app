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

  /// 清理代际：清理后旧代际的异步写入不再落盘。
  static int _generation = 0;

  static Future<LocalProfile?> read() async {
    final generation = _generation;
    // 安全存储读取异常向上抛出，由调用方区分“读取失败”和“没有身份”。
    final raw = await readSecure(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = LocalProfile.fromJson(jsonDecode(raw));
        if (parsed != null) return parsed;
      } catch (error) {
        debugPrint('读取本机身份失败：$error');
      }
    }
    return _migrateLegacy(generation);
  }

  static Future<bool> saveIdentity({
    required String username,
    required Profile profile,
  }) async {
    final generation = _generation;
    LocalProfile? previous;
    try {
      previous = await read();
    } catch (error) {
      debugPrint('读取旧身份失败，继续保存新身份：$error');
    }
    final termStart = previous != null && previous.username == username
        ? previous.termStart
        : '';
    return _write(
      LocalProfile(
        username: username,
        xh: profile.xh,
        xm: profile.xm,
        termStart: termStart,
      ),
      generation: generation,
    );
  }

  static Future<bool> saveTermStart(String termStart) async {
    final generation = _generation;
    LocalProfile? previous;
    try {
      previous = await read();
    } catch (error) {
      debugPrint('读取本机身份失败，跳过保存开学日期：$error');
      return false;
    }
    if (previous == null) return false;
    return _write(
      LocalProfile(
        username: previous.username,
        xh: previous.xh,
        xm: previous.xm,
        termStart: termStart,
      ),
      generation: generation,
    );
  }

  static Future<bool> clear() async {
    _generation++;
    var ok = true;
    try {
      await deleteSecure(_key);
    } catch (error) {
      debugPrint('清除本机身份失败：$error');
      ok = false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in _legacyKeys) {
        if (!await prefs.remove(key)) ok = false;
      }
    } catch (error) {
      debugPrint('清除旧版身份字段失败：$error');
      ok = false;
    }
    return ok;
  }

  static Future<LocalProfile?> _migrateLegacy(int generation) async {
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
    final saved = await _write(migrated, generation: generation);
    if (saved) {
      for (final key in _legacyKeys) {
        await prefs.remove(key);
      }
    }
    return migrated;
  }

  static Future<bool> _write(LocalProfile profile, {int? generation}) async {
    final expected = generation ?? _generation;
    if (expected != _generation) return false;
    final raw = jsonEncode(profile.toJson());
    try {
      await writeSecure(_key, raw);
      if (expected != _generation) {
        // 写入期间发生清理：只有当前值仍是本次写入内容时才删除，
        // 避免误删清理后新登录用户刚写入的身份。
        try {
          final current = await readSecure(_key);
          if (current == raw) await deleteSecure(_key);
        } catch (error) {
          debugPrint('回滚迟到身份写入失败：$error');
        }
        return false;
      }
      return true;
    } catch (error) {
      debugPrint('保存本机身份失败：$error');
      return false;
    }
  }
}
