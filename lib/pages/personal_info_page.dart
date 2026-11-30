import 'package:material_ui/material_ui.dart';

import '../models/models.dart';

/// 个人信息页：只展示本机已有的账号、学期与数据状态，不额外请求教务系统。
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
                      ],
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
                          status: demo
                              ? '演示数据 · 不写入缓存'
                              : schedule == null
                              ? '未缓存'
                              : '已缓存 · ${_timeText(schedule!.fetchedAt)}',
                        ),
                        _divider(scheme),
                        _DataRow(
                          icon: Icons.calendar_month_outlined,
                          label: '校历',
                          status: demo
                              ? '演示数据 · 不写入缓存'
                              : calendar == null
                              ? '未缓存'
                              : '已缓存',
                        ),
                        _divider(scheme),
                        _DataRow(
                          icon: Icons.bar_chart_outlined,
                          label: '成绩',
                          status: demo
                              ? '演示数据 · 不写入缓存'
                              : grades == null
                              ? '未缓存'
                              : '已缓存 · ${grades!.records.length} 条 · ${_timeText(grades!.fetchedAt)}',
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    '个人信息来自教务系统，仅保存在本机。更多学籍信息请以教务系统为准。',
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
