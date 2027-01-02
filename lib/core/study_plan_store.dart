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

  static const _targetCreditsKey = 'study_plan_target_credits_v1';
  static const _targetGpaKey = 'study_plan_target_gpa_v1';
  static const _targetScoreKey = 'study_plan_target_score_v1';
  static const _schoolCreditsKey = 'study_plan_school_credits_v1';
  static const _schoolCreditsAtKey = 'study_plan_school_credits_at_v1';
  static const _creditsManualKey = 'study_plan_credits_manual_v1';

  static Future<StudyPlanSettings> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final schoolAt = prefs.getInt(_schoolCreditsAtKey);
      return StudyPlanSettings(
        targetCredits:
            prefs.getDouble(_targetCreditsKey) ??
            StudyPlanSettings.defaults.targetCredits,
        targetGpa:
            prefs.getDouble(_targetGpaKey) ??
            StudyPlanSettings.defaults.targetGpa,
        targetScore:
            prefs.getDouble(_targetScoreKey) ??
            StudyPlanSettings.defaults.targetScore,
        schoolCredits: prefs.getDouble(_schoolCreditsKey),
        schoolCreditsAt: schoolAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(schoolAt),
        creditsManual: prefs.getBool(_creditsManualKey) ?? false,
      );
    } catch (error) {
      debugPrint('读取学业规划设置失败：$error');
      return StudyPlanSettings.defaults;
    }
  }

  static Future<bool> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var ok = true;
      for (final key in const [
        _targetCreditsKey,
        _targetGpaKey,
        _targetScoreKey,
        _schoolCreditsKey,
        _schoolCreditsAtKey,
        _creditsManualKey,
      ]) {
        if (!await prefs.remove(key)) ok = false;
      }
      return ok;
    } catch (error) {
      debugPrint('清除学业规划设置失败：$error');
      return false;
    }
  }

  /// 保存教务培养方案给出的毕业总学分与读取时间。
  static Future<void> saveSchoolCredits(double value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_schoolCreditsKey, value);
      await prefs.setInt(
        _schoolCreditsAtKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (error) {
      debugPrint('保存教务总学分失败：$error');
    }
  }

  static Future<void> saveCreditsManual(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_creditsManualKey, value);
    } catch (error) {
      debugPrint('保存总学分来源失败：$error');
    }
  }

  static Future<void> saveTargetCredits(double value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_targetCreditsKey, value);
    } catch (error) {
      debugPrint('保存目标学分失败：$error');
    }
  }

  static Future<void> saveTargetGpa(double value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_targetGpaKey, value);
    } catch (error) {
      debugPrint('保存目标绩点失败：$error');
    }
  }

  static Future<void> saveTargetScore(double value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_targetScoreKey, value);
    } catch (error) {
      debugPrint('保存目标均分失败：$error');
    }
  }
}
