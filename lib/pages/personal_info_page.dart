import 'package:material_ui/material_ui.dart';

import '../core/app_version.dart';
import '../models/models.dart';

/// 个人信息页：展示本机已有的身份、学籍、学业与数据状态，不额外请求教务系统。
class PersonalInfoPage extends StatelessWidget {
  const PersonalInfoPage({
    super.key,
    required this.profile,
    required this.username,
    required this.demo,
    required this.termStart,
    required this.currentWeek,
    this.schedule,
    this.calendar,
    this.grades,
  });

  final Profile profile;
  final String username;
  final bool demo;
  final String termStart;
  final int currentWeek;
  final ScheduleData? schedule;
  final CalendarData? calendar;
  final GradeData? grades;

  String get _initial {
    final source = profile.xm.isNotEmpty ? profile.xm : profile.xh;
    return source.isEmpty ? '?' : source.characters.first;
  }

  String get _effectiveTermStart {
    if (termStart.isNotEmpty) return termStart;
    return schedule?.termStartDate ?? '';
  }

  String get _semesterText {
    final semester = schedule?.currentSemester;
    if (semester == null || semester.label.isEmpty) return '尚未获取';
    return semester.label;
  }

  String get _weekText => currentWeek > 0 ? '第 $currentWeek 周' : '尚未确定';

  String get _dataSource => demo ? '内置演示数据' : '正方教务系统';

  String get _teachingWeeks {
    if (schedule == null) return '尚未获取';
    return '1 - ${schedule!.maxWeek} 周';
  }

  String get _courseCount {
    if (schedule == null) return '尚未获取';
    return '${schedule!.courses.length} 门';
  }

  String get _teacherCount {
    if (schedule == null) return '尚未获取';
    final names = schedule!.courses
        .map((course) => course.teacher.trim())
        .where((name) => name.isNotEmpty)
        .toSet();
    return '${names.length} 位';
  }

  String get _calendarText {
    final data = calendar;
    if (data == null) return '尚未获取';
    final kind = switch (data.kind) {
      CalendarKind.table => '表格',
      CalendarKind.image => '图片',
      CalendarKind.file => '文件',
    };
    final rows = data.rows.isEmpty ? '' : ' · ${data.rows.length} 行';
    final title = data.title.isEmpty ? '' : ' · ${data.title}';
    return '$kind$rows$title';
  }

  String get _creditsText =>
      grades == null ? '—' : _number(grades!.earnedCredits);

  String get _gpaText {
    if (grades == null || grades!.averageGradePoint <= 0) return '—';
    return grades!.averageGradePoint.toStringAsFixed(2);
  }

  String get _averageText {
    if (grades == null || grades!.averageScore <= 0) return '—';
    return grades!.averageScore.toStringAsFixed(1);
  }

  String get _passedCoursesText =>
      grades == null ? '—' : '${grades!.passedCourseCount} 门';

  String get _gradeNote {
    final data = grades;
    if (data == null) return '成绩尚未缓存';
    if (data.records.isEmpty) return '暂无成绩记录';
    return '基于 ${data.uniqueCourseCount} 门课程';
  }

  String get _scheduleStatus {
    final data = schedule;
    if (demo) {
      return '演示数据 · 不写入缓存 · ${data?.courses.length ?? 0} 门课';
    }
    if (data == null) return '未缓存';
    return '已缓存 · ${data.courses.length} 门课 · ${_timeText(data.fetchedAt)}';
  }

  String get _calendarStatus {
    final data = calendar;
    if (demo) {
      final kind = switch (data?.kind) {
        CalendarKind.table => '表格',
        CalendarKind.image => '图片',
        CalendarKind.file => '文件',
        null => '未加载',
      };
      return '演示数据 · 不写入缓存 · $kind';
    }
    if (data == null) return '未缓存';
    final kind = switch (data.kind) {
      CalendarKind.table => '表格',
      CalendarKind.image => '图片',
      CalendarKind.file => '文件',
    };
    final rows = data.rows.isEmpty ? '' : ' · ${data.rows.length} 行';
    return '已缓存 · $kind$rows';
  }

  String get _gradesStatus {
    final data = grades;
    if (demo) {
      return '演示数据 · 不写入缓存 · ${data?.records.length ?? 0} 条';
    }
    if (data == null) return '未缓存';
    return '已缓存 · ${data.records.length} 条 · ${data.termCount} 个学期 · ${_timeText(data.fetchedAt)}';
  }

  List<_InfoSpec> get _academicSpecs {
    final rows = <_InfoSpec>[];
    void add(IconData icon, String label, String value) {
      if (value.trim().isEmpty) return;
      rows.add(_InfoSpec(icon: icon, label: label, value: value.trim()));
    }

    add(Icons.account_balance_outlined, '学院', profile.college);
    add(Icons.school_outlined, '专业', profile.major);
    add(Icons.groups_outlined, '班级', profile.className);
    add(Icons.timeline_outlined, '年级', _gradeText(profile.gradeYear));
    add(Icons.wc_outlined, '性别', profile.gender);
    add(Icons.event_note_outlined, '入学时间', profile.enrollmentDate);
    add(Icons.verified_outlined, '学籍状态', profile.studentStatus);
    if (rows.isEmpty) {
      rows.add(
        const _InfoSpec(
          icon: Icons.info_outline,
          label: '学籍详情',
          value: '以教务系统为准',
        ),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('个人信息'), centerTitle: false),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            scheme.primary.withValues(alpha: 0.16),
                            scheme.surface,
                            scheme.secondary.withValues(alpha: 0.08),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: scheme.primary,
                            child: Text(
                              _initial,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.displayName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 23,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (demo) ...[
                                      const SizedBox(width: 8),
                                      _Tag(
                                        text: '演示',
                                        color: const Color(0xFFFFF3D6),
                                        textColor: const Color(0xFF9A6B00),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  profile.xh.isEmpty
                                      ? '学号尚未获取'
                                      : '学号 ${profile.xh}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  demo ? '演示账号 · 不连接教务系统' : '烟台理工学院 · 在校学生',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '学籍信息'),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < _academicSpecs.length; i++) ...[
                          if (i > 0) _divider(scheme),
                          _InfoRow(
                            icon: _academicSpecs[i].icon,
                            label: _academicSpecs[i].label,
                            value: _academicSpecs[i].value,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '学业概览'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 560 ? 4 : 2;
                          final width =
                              (constraints.maxWidth - 12 * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: _StatTile(
                                  icon: Icons.workspace_premium_outlined,
                                  label: '已获学分',
                                  value: _creditsText,
                                  note: _gradeNote,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _StatTile(
                                  icon: Icons.stars_outlined,
                                  label: '参考绩点',
                                  value: _gpaText,
                                  note: '学分加权绩点',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _StatTile(
                                  icon: Icons.analytics_outlined,
                                  label: '加权均分',
                                  value: _averageText,
                                  note: '通过课程加权',
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _StatTile(
                                  icon: Icons.task_alt_outlined,
                                  label: '通过课程',
                                  value: _passedCoursesText,
                                  note: _gradeNote,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '学习信息'),
                  Card(
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.menu_book_outlined,
                          label: '当前学期',
                          value: _semesterText,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.timelapse_outlined,
                          label: '当前周次',
                          value: _weekText,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.event_available_outlined,
                          label: '开学第一周',
                          value: _effectiveTermStart.isEmpty
                              ? '未设置'
                              : _effectiveTermStart,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.view_week_outlined,
                          label: '教学周',
                          value: _teachingWeeks,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.class_outlined,
                          label: '本学期课程',
                          value: _courseCount,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.co_present_outlined,
                          label: '任课教师',
                          value: _teacherCount,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.calendar_view_month_outlined,
                          label: '校历',
                          value: _calendarText,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '账号信息'),
                  Card(
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.badge_outlined,
                          label: '学号',
                          value: profile.xh.isEmpty ? '未获取' : profile.xh,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.person_outline,
                          label: '姓名',
                          value: profile.xm.isEmpty ? '未获取' : profile.xm,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.login_outlined,
                          label: '登录账号',
                          value: username.isEmpty ? profile.xh : username,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.school_outlined,
                          label: '身份',
                          value: demo ? '演示账号' : '学生',
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.database_outlined,
                          label: '数据来源',
                          value: _dataSource,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '本地数据'),
                  Card(
                    child: Column(
                      children: [
                        _DataRow(
                          icon: Icons.grid_view_outlined,
                          label: '课表',
                          status: _scheduleStatus,
                        ),
                        _divider(scheme),
                        _DataRow(
                          icon: Icons.calendar_month_outlined,
                          label: '校历',
                          status: _calendarStatus,
                        ),
                        _divider(scheme),
                        _DataRow(
                          icon: Icons.bar_chart_outlined,
                          label: '成绩',
                          status: _gradesStatus,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '隐私保护'),
                  Card(
                    child: Column(
                      children: [
                        _SecureRow(
                          icon: Icons.key_outlined,
                          title: '登录会话',
                          text: 'Cookie 存入系统安全存储',
                        ),
                        _divider(scheme),
                        _SecureRow(
                          icon: Icons.badge_outlined,
                          title: '学号与姓名',
                          text: '加密保存在系统安全存储',
                        ),
                        _divider(scheme),
                        _SecureRow(
                          icon: Icons.lock_outline,
                          title: '课表、校历、成绩',
                          text: 'AES-256-GCM 加密缓存',
                        ),
                        _divider(scheme),
                        _SecureRow(
                          icon: Icons.cloud_sync_outlined,
                          title: '更新检查',
                          text: '仅访问 GitHub Release，不上传个人信息',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionTitle(text: '本机信息'),
                  Card(
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.system_update_alt,
                          label: '当前版本',
                          value: appVersion,
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.storage_outlined,
                          label: '数据位置',
                          value: '仅本机加密存储',
                        ),
                        _divider(scheme),
                        _InfoRow(
                          icon: Icons.cloud_outlined,
                          label: '更新来源',
                          value: 'GitHub Release 自动检测',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    '个人信息来自教务系统，仅保存在本机。未显示的学籍字段请以教务系统为准。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: scheme.onSurface.withValues(alpha: 0.42),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider(ColorScheme scheme) => Divider(
    height: 1,
    indent: 56,
    color: scheme.outlineVariant.withValues(alpha: 0.35),
  );

  String _timeText(DateTime time) {
    String p(int n) => n < 10 ? '0$n' : '$n';
    return '${time.month}/${time.day} ${p(time.hour)}:${p(time.minute)}';
  }

  String _number(double value) {
    if (value == value.roundToDouble()) return '${value.toInt()}';
    return value.toStringAsFixed(1);
  }

  String _gradeText(String value) {
    if (RegExp(r'^\d{4}$').hasMatch(value)) return '$value 级';
    return value;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _InfoSpec {
  const _InfoSpec({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
  });

  final IconData icon;
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: scheme.primary.withValues(alpha: 0.8)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.58),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: scheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 21, color: scheme.primary.withValues(alpha: 0.72)),
          const SizedBox(width: 14),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              color: scheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.icon,
    required this.label,
    required this.status,
  });

  final IconData icon;
  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasData = !status.startsWith('未缓存');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 21, color: scheme.primary.withValues(alpha: 0.72)),
          const SizedBox(width: 14),
          Text(label, style: const TextStyle(fontSize: 14)),
          const Spacer(),
          Icon(
            hasData ? Icons.check_circle_outline : Icons.cloud_off_outlined,
            size: 17,
            color: hasData
                ? scheme.primary
                : scheme.onSurface.withValues(alpha: 0.38),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecureRow extends StatelessWidget {
  const _SecureRow({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 21, color: scheme.primary.withValues(alpha: 0.72)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.lock_outline,
            size: 18,
            color: scheme.primary.withValues(alpha: 0.65),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.text,
    required this.color,
    required this.textColor,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          color: textColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
