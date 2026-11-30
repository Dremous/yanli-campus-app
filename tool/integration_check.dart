// ignore_for_file: avoid_print
import 'package:yanli_campus/jwxt/client.dart';
import 'package:yanli_campus/jwxt/errors.dart';
import 'package:yanli_campus/jwxt/service.dart';

Future<void> main(List<String> args) async {
  final base = args.isEmpty ? 'http://127.0.0.1:3200' : args.first;

  final bad = JwxtClient(baseUrl: base);
  try {
    await bad.login('20230001', 'wrong');
    throw StateError('错误密码不应登录成功');
  } on JwxtException catch (e) {
    print('bad password -> ${e.code}');
  } finally {
    bad.close();
  }

  final client = JwxtClient(baseUrl: base);
  try {
    final profile = await client.login('20230001', '123456');
    print('login -> ${profile.xh} ${profile.xm}');

    final schedule = await loadSchedule(client, profile: profile);
    print(
      'schedule -> ${schedule.courses.length} courses, week ${schedule.currentWeek}, term ${schedule.termStartDate}',
    );
    if (schedule.courses.length != 5) throw StateError('课程数量不符');

    final calendar = await fetchCalendar(client);
    print(
      'calendar -> ${calendar.kind.name}, ${calendar.rows.length} rows, term ${calendar.termStartDate}',
    );
    if (calendar.rows.length != 20) throw StateError('校历行数不符');

    print('INTEGRATION OK');
  } finally {
    client.close();
  }
}
