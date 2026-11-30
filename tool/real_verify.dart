// 真实账号回归：只从环境变量读取账号密码，不写日志。
// 用法：JWXT_USER=学号 JWXT_PASS=密码 dart run tool/real_verify.dart
import 'dart:io';

import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/service.dart';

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
    stdout.writeln('LOGIN_OK xh=${profile.xh} xm=${profile.xm}');

    final semester = Platform.environment['VERIFY_SEMESTER'];
    final schedule = await loadSchedule(
      client,
      semester: semester,
      profile: profile,
    );
    stdout.writeln(
      'SCHEDULE_OK current=${schedule.currentSemester?.label} '
      'courses=${schedule.courses.length} sections=${schedule.sections.length} '
      'week=${schedule.currentWeek} termStart=${schedule.termStartDate} '
      'name=${schedule.profile?.xm} empty=${schedule.empty}',
    );
    for (final c in schedule.courses) {
      stdout.writeln(
        '  ${c.name} | 周${c.day} 第${c.startSection}-${c.endSection}节 | '
        '${c.room} | ${c.teacher} | ${c.weekText}',
      );
    }

    final calendar = await fetchCalendar(
      client,
      termStart: schedule.termStartDate,
      semesterLabel: schedule.currentSemester?.label,
    );
    stdout.writeln(
      'CALENDAR_OK kind=${calendar.kind.name} title=${calendar.title} '
      'rows=${calendar.rows.length} termStart=${calendar.termStartDate} '
      'source=${calendar.remoteUrl}',
    );
    if (calendar.rows.isNotEmpty) {
      stdout.writeln('  HEADER ${calendar.columns.join(' | ')}');
      stdout.writeln('  ROW1 ${calendar.rows.first.join(' | ')}');
      stdout.writeln('  ROW${calendar.rows.length} ${calendar.rows.last.join(' | ')}');
    }
  } finally {
    client.close();
  }
}
