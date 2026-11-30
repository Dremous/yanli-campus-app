import 'dart:io';
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/service.dart' as jwxt;

Future<void> main() async {
  final user = Platform.environment['JWXT_USER'] ?? '';
  final pass = Platform.environment['JWXT_PASS'] ?? '';
  if (user.isEmpty || pass.isEmpty) {
    stderr.writeln('缺少 JWXT_USER / JWXT_PASS');
    exitCode = 2;
    return;
  }
  final client = JwxtClient();
  try {
    final profile = await client.login(user, pass);
    stdout.writeln('LOGIN_OK xh=${profile.xh}');
    final grades = await jwxt.loadGrades(client);
    stdout.writeln(
      'GRADES_OK records=${grades.records.length} total=${grades.totalCount} '
      'terms=${grades.termCount} unique=${grades.uniqueCourseCount} '
      'passed=${grades.passedCourseCount} credits=${grades.earnedCredits} '
      'avg=${grades.averageScore.toStringAsFixed(2)} '
      'gpa=${grades.averageGradePoint.toStringAsFixed(2)} warning=${grades.warning}',
    );
    for (final term in grades.terms) {
      stdout.writeln(
        'TERM ${term.label} records=${term.recordCount} '
        'passed=${term.passedRecords.length} avg=${term.averageScore.toStringAsFixed(1)}',
      );
    }
  } finally {
    client.close();
  }
}
