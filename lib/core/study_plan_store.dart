import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 学业规划设置：目标总学分、目标绩点与目标均分。
///
/// 这些只是本机估算参数，不涉及账号隐私，使用 SharedPreferences 保存。
/// `schoolCredits` 是教务「学生学业情况」培养方案给出的毕业总学分，
/// 用于在没有网络或教务维护时仍能显示上次读取到的口径。
class StudyPlanSettings {
  const StudyPlanSettings({
    required this.targetCredits,
    required this.targetGpa,
    required this.targetScore,
    this.schoolCredits,
    this.schoolCreditsAt,
    this.creditsManual = false,
  });

  final double targetCredits;
  final double targetGpa;
  final double targetScore;
  final double? schoolCredits;
  final DateTime? schoolCreditsAt;
  final bool creditsManual;

  static const defaults = StudyPlanSettings(
    targetCredits: 160,
    targetGpa: 3.5,
    targetScore: 80,
  );
}

class StudyPlanStore {
  StudyPlanStore._();

  static const _prefix = 'study_plan_v2';
  static const _legacyKeys = [
    'study_plan_target_credits_v1',
    'study_plan_target_gpa_v1',
    'study_plan_target_score_v1',
    'study_plan_school_credits_v1',
    'study_plan_school_credits_at_v1',
    'study_plan_credits_manual_v1',
  ];

  static String _key(String username, String field) =>
      '${_prefix}_${Uri.encodeComponent(username)}_$field';

  static Future<StudyPlanSettings> read(String username) async {
    if (username.isEmpty) return StudyPlanSettings.defaults;
    try {
      final prefs = await SharedPreferences.getInstance();
      final schoolAt = prefs.getInt(_key(username, 'school_credits_at'));
      return StudyPlanSettings(
        targetCredits:
            prefs.getDouble(_key(username, 'target_credits')) ??
            StudyPlanSettings.defaults.targetCredits,
        targetGpa:
            prefs.getDouble(_key(username, 'target_gpa')) ??
            StudyPlanSettings.defaults.targetGpa,
        targetScore:
            prefs.getDouble(_key(username, 'target_score')) ??
            StudyPlanSettings.defaults.targetScore,
        schoolCredits: prefs.getDouble(_key(username, 'school_credits')),
        schoolCreditsAt: schoolAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(schoolAt),
        creditsManual: prefs.getBool(_key(username, 'credits_manual')) ?? false,
      );
    } catch (error) {
      debugPrint('读取学业规划设置失败：$error');
      return StudyPlanSettings.defaults;
    }
  }

  /// 清除本机所有账号的学业规划设置与旧版全局键。
  static Future<bool> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = _legacyKeys.toSet();
      final keys = prefs
          .getKeys()
          .where(
            (key) => key.startsWith('${_prefix}_') || legacy.contains(key),
          )
          .toList();
      var ok = true;
      for (final key in keys) {
        if (!await prefs.remove(key)) ok = false;
      }
      return ok;
    } catch (error) {
      debugPrint('清除学业规划设置失败：$error');
      return false;
    }
  }

  /// 保存教务培养方案给出的毕业总学分与读取时间。
  static Future<void> saveSchoolCredits(String username, double value) async {
    if (username.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_key(username, 'school_credits'), value);
      await prefs.setInt(
        _key(username, 'school_credits_at'),
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (error) {
      debugPrint('保存教务总学分失败：$error');
    }
  }

  static Future<void> saveCreditsManual(String username, bool value) async {
    if (username.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key(username, 'credits_manual'), value);
    } catch (error) {
      debugPrint('保存总学分来源失败：$error');
    }
  }

  static Future<void> saveTargetCredits(String username, double value) async {
    if (username.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_key(username, 'target_credits'), value);
    } catch (error) {
      debugPrint('保存目标学分失败：$error');
    }
  }

  static Future<void> saveTargetGpa(String username, double value) async {
    if (username.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_key(username, 'target_gpa'), value);
    } catch (error) {
      debugPrint('保存目标绩点失败：$error');
    }
  }

  static Future<void> saveTargetScore(String username, double value) async {
    if (username.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_key(username, 'target_score'), value);
    } catch (error) {
      debugPrint('保存目标均分失败：$error');
    }
  }
}
