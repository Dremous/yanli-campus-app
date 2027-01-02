import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yanli_campus/core/study_plan_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('学业规划设置按学号隔离', () async {
    SharedPreferences.setMockInitialValues({});
    await StudyPlanStore.saveTargetGpa('2024001', 4.2);
    await StudyPlanStore.saveTargetScore('2024001', 88);
    await StudyPlanStore.saveTargetCredits('2024001', 123);
    await StudyPlanStore.saveSchoolCredits('2024001', 150);
    await StudyPlanStore.saveCreditsManual('2024001', true);

    final first = await StudyPlanStore.read('2024001');
    expect(first.targetGpa, 4.2);
    expect(first.targetScore, 88);
    expect(first.targetCredits, 123);
    expect(first.schoolCredits, 150);
    expect(first.creditsManual, isTrue);

    final second = await StudyPlanStore.read('2024002');
    expect(second.targetGpa, StudyPlanSettings.defaults.targetGpa);
    expect(second.targetScore, StudyPlanSettings.defaults.targetScore);
    expect(second.targetCredits, StudyPlanSettings.defaults.targetCredits);
    expect(second.schoolCredits, isNull);
    expect(second.creditsManual, isFalse);
  });

  test('clearAll 清除所有账号与旧版全局学业规划设置', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('study_plan_target_gpa_v1', 4.4);
    await StudyPlanStore.saveTargetGpa('2024001', 4.2);
    await StudyPlanStore.saveTargetCredits('2024002', 130);

    expect(await StudyPlanStore.clearAll(), isTrue);
    expect((await StudyPlanStore.read('2024001')).targetGpa, 3.5);
    expect((await StudyPlanStore.read('2024002')).targetCredits, 160);
    expect(prefs.getDouble('study_plan_target_gpa_v1'), isNull);
    expect(
      prefs.getKeys().where((key) => key.startsWith('study_plan')),
      isEmpty,
    );
  });
}
