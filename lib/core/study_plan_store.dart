import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 学业规划设置：目标总学分、目标绩点与目标均分。
///
/// 这些只是本机估算参数，不涉及账号隐私，使用 SharedPreferences 保存。
class StudyPlanSettings {
  const StudyPlanSettings({
    required this.targetCredits,
    required this.targetGpa,
    required this.targetScore,
  });

  final double targetCredits;
  final double targetGpa;
  final double targetScore;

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

  static Future<StudyPlanSettings> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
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
      );
    } catch (error) {
      debugPrint('读取学业规划设置失败：$error');
      return StudyPlanSettings.defaults;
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
