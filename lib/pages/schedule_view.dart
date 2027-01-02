import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/term.dart';
import '../models/models.dart';
import '../widgets/course_sheet.dart';

class ScheduleView extends StatefulWidget {
  const ScheduleView({
    super.key,
    required this.data,
    required this.loading,
    required this.error,
    required this.termStartOverride,
    required this.onLoad,
    required this.onRetry,
    this.calendar,
  });

  final ScheduleData? data;
  final bool loading;
  final String? error;
  final String termStartOverride;
  final Future<void> Function({String? semester}) onLoad;
  final VoidCallback onRetry;
  final CalendarData? calendar;

  @override
  State<ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<ScheduleView> {
  int _week = 1;
  String? _semester;

  @override
  void initState() {
    super.initState();
    _syncFromData(resetWeek: true);
  }

  @override
  void didUpdateWidget(covariant ScheduleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) {
      final oldSemester = oldWidget.data?.currentSemester?.value;
      final newSemester = widget.data?.currentSemester?.value;
      _syncFromData(resetWeek: oldSemester != newSemester);
    } else if (!widget.loading && oldWidget.loading) {
      // 学期切换失败或没有返回新数据时，把下拉框恢复到当前实际展示的学期。
      _syncFromData(resetWeek: false);
    } else if (widget.termStartOverride != oldWidget.termStartOverride) {
      _syncFromData(resetWeek: true);
    }
  }

  void _syncFromData({required bool resetWeek}) {
    final data = widget.data;
    if (data == null) return;
    final current = _weekNow(data);
    final maxWeek = _maxWeek(data, current);
    final nextWeek = resetWeek
        ? (current > 0 ? current : 1)
        : (_week < 1 ? 1 : (_week > maxWeek ? maxWeek : _week));
    final visible = _visibleSemesters(data);
    final currentSemester = data.currentSemester?.value;
    setState(() {
      _week = nextWeek;
      _semester = visible.any((s) => s.value == currentSemester)
          ? currentSemester
          : (visible.isEmpty ? null : visible.first.value);
    });
  }

  bool _isCurrentSemester(ScheduleData data) =>
      data.currentSemester?.isCurrentAt(DateTime.now()) ?? false;

  /// 仅当前学期返回真实周次；历史学期返回 0，不显示“本周”标记。
  int _weekNow(ScheduleData data) {
    if (!_isCurrentSemester(data)) return 0;
    final text = widget.termStartOverride.isNotEmpty
        ? widget.termStartOverride
        : data.termStartDate;
    final start = parseDate(text);
    final raw = start != null
        ? weekOfTerm(start)
        : (data.currentWeek > 0 ? data.currentWeek : 1);
    final max = _maxWeek(data, raw);
    if (raw < 1) return 1;
    if (raw > max) return max;
    return raw;
  }

  int _maxWeek(ScheduleData data, int current) {
    var max = 20;
    if (data.maxWeek > max) max = data.maxWeek;
    if (current > max) max = current;
    final calendarRows = widget.calendar?.rows.length ?? 0;
    if (calendarRows > max) max = calendarRows;
    // 校历表格偶尔会把节假日行也算进去；30 周足够覆盖正常学期。
    if (max < 1) return 1;
    if (max > 30) return 30;
    return max;
  }

  List<Semester> _visibleSemesters(ScheduleData data) {
    final current = currentAcademicSemester(DateTime.now());
    return data.semesters
        .where((s) => !s.isThirdTerm && !s.isAfter(current))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final scheme = Theme.of(context).colorScheme;
    final currentWeek = data == null ? 0 : _weekNow(data);

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => widget.onLoad(semester: _semester),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(context, data),
                  const SizedBox(height: 16),
                  if (data != null) _controls(context, data, currentWeek),
                  if (data != null) const SizedBox(height: 14),
                  if (widget.loading && data != null)
                    const LinearProgressIndicator(minHeight: 2),
                  if (widget.loading && data != null) const SizedBox(height: 8),
                  if (data == null && widget.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 72),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (data == null)
                    _StatusCard(
                      icon: Icons.cloud_download_outlined,
                      title: widget.error == null ? '还没有课表数据' : '课表加载失败',
                      message: widget.error ?? '点击刷新从教务系统获取，之后打开将直接使用本地缓存',
                      actionLabel: widget.error == null ? '刷新' : '重试',
                      onAction: widget.onRetry,
                    )
                  else ...[
                    if (widget.error != null)
                      _InlineError(
                        message: widget.error!,
                        onRetry: () {
                          widget.onLoad(semester: _semester);
                        },
                      ),
                    if (data.warning.isNotEmpty)
                      _InlineWarning(message: data.warning),
                    _ScheduleGrid(
                      data: data,
                      week: _week,
                      currentWeek: currentWeek,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '数据来自教务系统，最近更新 ${_timeText(data.fetchedAt)}'
                      '${data.demo ? ' · 演示模式' : ''}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ScheduleData? data) {
    final scheme = Theme.of(context).colorScheme;
    final name = data?.profile?.displayName ?? '我的课表';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '课表',
                    style: const TextStyle(
                      fontSize: 20,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (data?.demo == true) ...[
                    const SizedBox(width: 8),
                    _Pill(
                      text: '演示',
                      color: const Color(0xFF9A6B00),
                      background: const Color(0xFFFFF3D6),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                data == null
                    ? '还没有缓存，点击刷新获取'
                    : '$name · ${data.currentSemester?.label ?? ''}',
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: '刷新',
          onPressed: widget.loading
              ? null
              : () => widget.onLoad(semester: _semester),
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Widget _controls(BuildContext context, ScheduleData data, int currentWeek) {
    final scheme = Theme.of(context).colorScheme;
    final semesters = _visibleSemesters(data);
    final values = semesters.map((s) => s.value).toSet();
    final currentValue = data.currentSemester?.value;
    final value = values.contains(_semester)
        ? _semester
        : (values.contains(currentValue)
              ? currentValue
              : (semesters.isEmpty ? null : semesters.first.value));
    final maxWeek = _maxWeek(data, currentWeek);
    final start = parseDate(
      _isCurrentSemester(data) && widget.termStartOverride.isNotEmpty
          ? widget.termStartOverride
          : data.termStartDate,
    );
    final range = start == null
        ? ''
        : '${formatMd(dateOfWeek(start, _week, 1))} - ${formatMd(dateOfWeek(start, _week, 7))}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.school_outlined, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: value,
                      borderRadius: BorderRadius.circular(12),
                      items: semesters
                          .map(
                            (s) => DropdownMenuItem<String>(
                              value: s.value,
                              child: Text(
                                s.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: widget.loading
                          ? null
                          : (v) {
                              if (v == null) return;
                              setState(() => _semester = v);
                              widget.onLoad(semester: v);
                            },
                    ),
                  ),
                ),
                if (widget.loading)
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '第 $_week 周',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (currentWeek > 0 && _week == currentWeek) ...[
                  const SizedBox(width: 8),
                  _Pill(
                    text: '本周',
                    color: scheme.primary,
                    background: scheme.primary.withValues(alpha: 0.10),
                  ),
                ],
                if (range.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Text(
                    range,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
                const Spacer(),
                if (currentWeek > 0 && _week != currentWeek)
                  TextButton(
                    onPressed: () => setState(() => _week = currentWeek),
                    child: const Text('回到本周'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: maxWeek,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final week = index + 1;
                  final selected = week == _week;
                  return ChoiceChip(
                    label: Text('$week'),
                    selected: selected,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected
                          ? scheme.primary
                          : scheme.onSurface.withValues(alpha: 0.65),
                    ),
                    selectedColor: scheme.primary.withValues(alpha: 0.12),
                    side: BorderSide(
                      color: selected
                          ? scheme.primary.withValues(alpha: 0.35)
                          : scheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                    onSelected: (_) => setState(() => _week = week),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeText(DateTime time) {
    String p(int n) => n < 10 ? '0$n' : '$n';
    return '${time.month}/${time.day} ${p(time.hour)}:${p(time.minute)}';
  }
}

class _ScheduleGrid extends StatelessWidget {
  const _ScheduleGrid({
    required this.data,
    required this.week,
    required this.currentWeek,
  });

  final ScheduleData data;
  final int week;
  final int currentWeek;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final today = DateTime.now().weekday;
    final highlightToday = week == currentWeek;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 980 ? 980.0 : constraints.maxWidth;
        const timeWidth = 50.0;
        const rowHeight = 64.0;
        final colWidth = (width - timeWidth) / 7;
        final gridHeight = data.sections.length * rowHeight;

        return Center(
          child: SizedBox(
            width: width,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    height: 42,
                    color: scheme.primary.withValues(
                      alpha: dark ? 0.16 : 0.055,
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: timeWidth),
                        for (final day in data.days)
                          SizedBox(
                            width: colWidth,
                            child: Center(
                              child: Text(
                                day.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight:
                                      (highlightToday && day.index == today)
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: (highlightToday && day.index == today)
                                      ? scheme.primary
                                      : scheme.onSurface.withValues(
                                          alpha: 0.62,
                                        ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: gridHeight,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _GridPainter(
                              timeWidth: timeWidth,
                              colWidth: colWidth,
                              rowHeight: rowHeight,
                              rows: data.sections.length,
                              lineColor: scheme.outlineVariant.withValues(
                                alpha: dark ? 0.25 : 0.45,
                              ),
                            ),
                          ),
                        ),
                        if (highlightToday && today >= 1 && today <= 7)
                          Positioned(
                            left: timeWidth + (today - 1) * colWidth,
                            top: 0,
                            bottom: 0,
                            width: colWidth,
                            child: ColoredBox(
                              color: scheme.primary.withValues(
                                alpha: dark ? 0.07 : 0.035,
                              ),
                            ),
                          ),
                        for (var i = 0; i < data.sections.length; i++)
                          Positioned(
                            left: 0,
                            top: i * rowHeight,
                            width: timeWidth,
                            height: rowHeight,
                            child: _SectionLabel(
                              section: data.sections[i],
                              rowHeight: rowHeight,
                            ),
                          ),
                        for (final course in data.courses)
                          if (course.visibleInWeek(week) &&
                              course.day >= 1 &&
                              course.day <= 7)
                            Positioned(
                              left: timeWidth + (course.day - 1) * colWidth + 2,
                              top: (course.startSection - 1) * rowHeight + 2,
                              width: colWidth - 4,
                              height: course.span * rowHeight - 4,
                              child: _CourseBlock(
                                course: course,
                                data: data,
                                compact: colWidth < 62,
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.section, required this.rowHeight});

  final Section section;
  final double rowHeight;

  String _shortTime(String value) {
    final text = value.trim();
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(text);
    if (match == null) return text;
    final hour = match.group(1)!.padLeft(2, '0');
    final minute = match.group(2)!;
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${section.index}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          if (section.start.isNotEmpty)
            Text(
              _shortTime(section.start),
              style: TextStyle(
                fontSize: 8.5,
                height: 1.3,
                color: scheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
        ],
      ),
    );
  }
}

class _CourseBlock extends StatelessWidget {
  const _CourseBlock({
    required this.course,
    required this.data,
    required this.compact,
  });

  final Course course;
  final ScheduleData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = AppColors.course(course.color);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showCourseSheet(
          context,
          course: course,
          color: color,
          sections: data.sections,
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(compact ? 4 : 6, 5, 4, 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: dark ? 0.26 : 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                course.name,
                maxLines: compact ? 4 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 9.5 : 11,
                  height: 1.18,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              if (course.span > 1 && course.room.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  course.room,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 8 : 9,
                    height: 1.15,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.timeWidth,
    required this.colWidth,
    required this.rowHeight,
    required this.rows,
    required this.lineColor,
  });

  final double timeWidth;
  final double colWidth;
  final double rowHeight;
  final int rows;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;

    for (var c = 0; c <= 7; c++) {
      final x = timeWidth + c * colWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var r = 0; r <= rows; r++) {
      final y = r * rowHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.rows != rows ||
      old.colWidth != colWidth ||
      old.rowHeight != rowHeight ||
      old.lineColor != lineColor;
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.background,
  });

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          children: [
            Icon(
              icon,
              size: 42,
              color: scheme.onSurface.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: scheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, color: scheme.error),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}

class _InlineWarning extends StatelessWidget {
  const _InlineWarning({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Color(0xFF9A6B00)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF7A5500)),
            ),
          ),
        ],
      ),
    );
  }
}
