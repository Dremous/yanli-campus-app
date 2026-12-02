import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/models/models.dart';

GradeRecord _record({
  required String key,
  required String courseCode,
  required String scoreText,
  required double credits,
  double? score,
  double? gradePoint,
  bool degreeCourse = false,
}) {
  return GradeRecord(
    key: key,
    academicYear: '2025-2026',
    semester: '1',
    courseCode: courseCode,
    courseName: '课程$courseCode',
    scoreText: scoreText,
    credits: credits,
    score: score,
    gradePoint: gradePoint,
    degreeCourse: degreeCourse,
  );
}

void main() {
  final data = GradeData(
    totalCount: 3,
    fetchedAt: DateTime(2026, 11, 30),
    records: [
      _record(
        key: 'a',
        courseCode: 'A',
        scoreText: '90',
        credits: 10,
        score: 90,
        gradePoint: 4.0,
        degreeCourse: true,
      ),
      _record(
        key: 'b',
        courseCode: 'B',
        scoreText: '90',
        credits: 10,
        score: 90,
        gradePoint: 4.0,
      ),
      _record(
        key: 'c',
        courseCode: 'C',
        scoreText: '50',
        credits: 3,
        score: 50,
        gradePoint: 1.0,
        degreeCourse: true,
      ),
    ],
  );

  test('学分与毕业预警统计', () {
    expect(data.earnedCredits, 20);
    expect(data.gpaCredits, 20);
    expect(data.scoredCredits, 20);
    expect(data.failedCourseCount, 1);
    expect(data.failedDegreeCourseCount, 1);
    expect(data.failedRecords.single.courseCode, 'C');
  });

  test('目标绩点计算器：可达、临界与不可达', () {
    final possible = GradeProjection.gpa(
      data,
      targetGpa: 4.5,
      targetCredits: 40,
    );
    expect(possible.state, GradeProjectionState.possible);
    expect(possible.requiredValue, closeTo(5.0, 0.001));

    final impossible = GradeProjection.gpa(
      data,
      targetGpa: 4.8,
      targetCredits: 40,
    );
    expect(impossible.state, GradeProjectionState.impossible);
    expect(impossible.requiredValue, closeTo(5.6, 0.001));

    final achieved = GradeProjection.gpa(
      data,
      targetGpa: 4.0,
      targetCredits: 20,
    );
    expect(achieved.state, GradeProjectionState.achieved);
    expect(achieved.remainingCredits, 0);
  });

  test('目标均分计算器：按已通过学分加权反推', () {
    final possible = GradeProjection.score(
      data,
      targetScore: 95,
      targetCredits: 40,
    );
    expect(possible.state, GradeProjectionState.possible);
    expect(possible.requiredValue, closeTo(100, 0.001));

    final impossible = GradeProjection.score(
      data,
      targetScore: 96,
      targetCredits: 40,
    );
    expect(impossible.state, GradeProjectionState.impossible);
    expect(impossible.requiredValue, closeTo(102, 0.001));
  });
}
