import '../jwxt/client.dart';
import '../jwxt/errors.dart';
import '../jwxt/service.dart' as jwxt;
import '../models/demo_data.dart';
import '../models/models.dart';

class AppSession {
  AppSession({
    required this.profile,
    this.client,
    this.demo = false,
    this.username = '',
    this.termStartOverride = '',
    this.remember = true,
  });

  Profile profile;
  final JwxtClient? client;
  final bool demo;
  final String username;
  String termStartOverride;

  /// 关闭“自动登录”时不读写本机身份与业务缓存。
  final bool remember;

  ScheduleData? schedule;
  GradeData? grades;

  Future<void> ensureLoggedIn() async {
    if (demo) return;
    if (!await client!.verifySession()) {
      throw JwxtException('SESSION_EXPIRED', '登录状态已失效，请重新登录');
    }
  }

  Future<ScheduleData> loadSchedule({String? semester}) async {
    if (demo) {
      final data = DemoData.schedule(semester: semester);
      schedule = data;
      return data;
    }
    final data = await jwxt.loadSchedule(
      client!,
      semester: semester,
      profile: profile,
      termStartOverride: termStartOverride,
    );
    if (data.profile != null && data.profile!.xm.isNotEmpty) {
      profile = data.profile!;
    }
    schedule = data;
    return data;
  }

  Future<GradeData> loadGrades() async {
    if (demo) {
      final data = DemoData.grades();
      grades = data;
      return data;
    }
    final data = await jwxt.loadGrades(client!);
    grades = data;
    return data;
  }

  /// 学业规划里「毕业所需总学分」的教务口径；演示模式不伪造教务数据。
  Future<GraduationRequirement?> loadGraduationRequirement() async {
    if (demo) return null;
    return jwxt.loadGraduationRequirement(client!);
  }

  Future<CalendarData> loadCalendar({
    String? semesterLabel,
    String? termStart,
  }) async {
    if (demo) return DemoData.calendar();
    return jwxt.fetchCalendar(
      client!,
      termStart: termStart ??
          (termStartOverride.isNotEmpty
              ? termStartOverride
              : (schedule?.termStartDate ?? '')),
      semesterLabel: semesterLabel ?? schedule?.currentSemester?.label,
    );
  }

  void close() {
    client?.close();
  }
}
