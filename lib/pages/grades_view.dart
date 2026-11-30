import 'package:material_ui/material_ui.dart';

import '../models/models.dart';

class GradesView extends StatefulWidget {
  const GradesView({
    super.key,
    required this.data,
    required this.loading,
    required this.error,
    required this.onRefresh,
  });

  final GradeData? data;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;

  @override
  State<GradesView> createState() => _GradesViewState();
}

class _GradesViewState extends State<GradesView> {
  String? _termKey;

  @override
  void didUpdateWidget(covariant GradesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) {
      final terms = widget.data?.terms ?? const <GradeTerm>[];
      if (_termKey != null && !terms.any((t) => t.termKey == _termKey)) {
        _termKey = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '成绩',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                if (data?.demo == true) ...[
                                  const SizedBox(width: 8),
                                  const _DemoBadge(),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              data == null
                                  ? '学期成绩 · 学分绩点'
                                  : data.empty
                                  ? '暂无成绩记录'
                                  : '${data.totalCount} 条记录 · ${data.termCount} 个学期',
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '刷新成绩',
                        onPressed: widget.loading ? null : widget.onRefresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (data == null && widget.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 72),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (data == null)
                    _StatusCard(
                      title: widget.error == null ? '还没有成绩数据' : '成绩加载失败',
                      message: widget.error ?? '点击刷新从教务系统获取，之后打开直接使用本地缓存',
                      actionLabel: widget.error == null ? '获取成绩' : '重新加载',
                      onRetry: widget.onRefresh,
                    )
                  else ...[
                    if (widget.loading)
                      const LinearProgressIndicator(minHeight: 2),
                    if (widget.error != null) ...[
                      const SizedBox(height: 8),
                      _ErrorBanner(
                        message: widget.error!,
                        onRetry: widget.onRefresh,
                      ),
                    ],
                    if (data.empty)
                      _EmptyCard(onRefresh: widget.onRefresh)
                    else ...[
                      const SizedBox(height: 16),
                      _OverviewCard(data: data),
                      const SizedBox(height: 18),
                      _TermFilter(
                        terms: data.terms,
                        selected: _termKey,
                        onSelected: (key) => setState(() => _termKey = key),
                      ),
                      const SizedBox(height: 22),
                      ..._buildTermSections(context, data),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      '成绩数据来自教务系统，仅供参考，以教务处出具的成绩单为准。',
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

  List<Widget> _buildTermSections(BuildContext context, GradeData data) {
    final terms = data.terms;
    final visible = _termKey == null
        ? terms
        : terms.where((t) => t.termKey == _termKey).toList();
    if (visible.isEmpty) {
      return const [_EmptyCard(message: '该学期暂无成绩记录')];
    }
    final widgets = <Widget>[];
    for (var i = 0; i < visible.length; i++) {
      if (i > 0) widgets.add(const SizedBox(height: 26));
      widgets.add(_TermSection(term: visible[i]));
    }
    return widgets;
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.data});

  final GradeData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              scheme.primary,
              Color.lerp(
                scheme.primary,
                const Color(0xFF10204A),
                isDark ? 0.55 : 0.35,
              )!,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '学业概览',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '按最佳成绩估算',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${data.uniqueCourseCount} 门课程 · ${data.passedCourseCount} 门已通过',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    value: _number(data.earnedCredits, 1),
                    label: '已获学分',
                  ),
                ),
                _MetricDivider(),
                Expanded(
                  child: _Metric(
                    value: data.averageGradePoint > 0
                        ? data.averageGradePoint.toStringAsFixed(2)
                        : '—',
                    label: '参考绩点',
                  ),
                ),
                _MetricDivider(),
                Expanded(
                  child: _Metric(
                    value: data.averageScore > 0
                        ? data.averageScore.toStringAsFixed(1)
                        : '—',
                    label: '加权均分',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.white.withValues(alpha: 0.16),
    );
  }
}

class _TermFilter extends StatelessWidget {
  const _TermFilter({
    required this.terms,
    required this.selected,
    required this.onSelected,
  });

  final List<GradeTerm> terms;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ChoiceChip(
            label: const Text('全部学期'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
            showCheckmark: false,
            side: BorderSide(
              color: selected == null
                  ? scheme.primary.withValues(alpha: 0.35)
                  : scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          for (final term in terms) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(_shortTermLabel(term)),
              selected: selected == term.termKey,
              onSelected: (_) => onSelected(term.termKey),
              showCheckmark: false,
              side: BorderSide(
                color: selected == term.termKey
                    ? scheme.primary.withValues(alpha: 0.35)
                    : scheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TermSection extends StatelessWidget {
  const _TermSection({required this.term});

  final GradeTerm term;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avg = term.averageScore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                term.label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${term.recordCount} 条${avg > 0 ? ' · 均分 ${avg.toStringAsFixed(1)}' : ''}',
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 720;
            final width = twoColumns
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final record in term.records)
                  SizedBox(
                    width: width,
                    child: _GradeCard(record: record),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.record});

  final GradeRecord record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _gradeColor(context, record);
    final tags = _tags(record);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showDetail(context, record),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 58,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.courseName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 5, runSpacing: 4, children: tags),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (record.courseCode.isNotEmpty) record.courseCode,
                        if (record.courseType.isNotEmpty) record.courseType,
                        record.creditsText,
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurface.withValues(alpha: 0.52),
                      ),
                    ),
                    if (record.teacher.isNotEmpty ||
                        record.department.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (record.teacher.isNotEmpty) record.teacher,
                          if (record.department.isNotEmpty) record.department,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurface.withValues(alpha: 0.42),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ScoreBlock(record: record, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBlock extends StatelessWidget {
  const _ScoreBlock({required this.record, required this.color});

  final GradeRecord record;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = record.scoreText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(11),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: text.characters.length >= 3 ? 16 : 22,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '绩点 ${record.gradePointText}',
          style: TextStyle(
            fontSize: 10,
            color: scheme.onSurface.withValues(alpha: 0.46),
          ),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.message,
    required this.onRetry,
    this.title = '成绩加载失败',
    this.actionLabel = '重新加载',
  });

  final String message;
  final Future<void> Function() onRetry;
  final String title;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 30),
        child: Column(
          children: [
            Icon(
              Icons.school_outlined,
              size: 44,
              color: scheme.primary.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: scheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({this.message = '暂无成绩记录', this.onRefresh});

  final String message;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 38, 24, 34),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 42,
              color: scheme.primary.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              '成绩发布后点击刷新获取，日常打开使用本地缓存。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurface.withValues(alpha: 0.48),
              ),
            ),
            if (onRefresh != null) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('刷新'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 11.5, color: scheme.error),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('重试', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(99),
      ),
      child: const Text(
        '演示',
        style: TextStyle(
          fontSize: 10.5,
          color: Color(0xFF9A6B00),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

List<Widget> _tags(GradeRecord record) {
  final out = <Widget>[];
  if (record.isFailed) out.add(const _Tag('未通过', tone: _TagTone.error));
  if (record.isRetake) out.add(const _Tag('重修', tone: _TagTone.warn));
  if (record.isMakeup) out.add(const _Tag('补考', tone: _TagTone.warn));
  if (record.degreeCourse) out.add(const _Tag('学位课'));
  if (record.hasRemark) out.add(_Tag(record.remark, tone: _TagTone.warn));
  if (record.invalid) out.add(const _Tag('成绩作废', tone: _TagTone.error));
  return out;
}

enum _TagTone { normal, warn, error }

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.tone = _TagTone.normal});

  final String text;
  final _TagTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (tone) {
      _TagTone.error => scheme.error,
      _TagTone.warn => const Color(0xFF9A6B00),
      _TagTone.normal => scheme.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

void _showDetail(BuildContext context, GradeRecord record) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final color = _gradeColor(ctx, record);
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      record.courseName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      record.scoreText,
                      style: TextStyle(
                        color: color,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${record.termLabel} · ${record.courseType}',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurface.withValues(alpha: 0.52),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 5, runSpacing: 5, children: _tags(record)),
              const SizedBox(height: 16),
              const Divider(),
              _DetailRow(label: '课程代码', value: record.courseCode),
              _DetailRow(label: '课程性质', value: record.courseType),
              _DetailRow(label: '学分', value: record.creditsText),
              _DetailRow(label: '成绩', value: record.scoreText),
              _DetailRow(label: '学分绩点', value: record.gradePointText),
              _DetailRow(label: '考核方式', value: record.examType),
              _DetailRow(label: '课程标记', value: record.courseAttribute),
              _DetailRow(label: '课程类别', value: record.courseCategory),
              _DetailRow(label: '任课教师', value: record.teacher),
              _DetailRow(label: '开课学院', value: record.department),
              _DetailRow(label: '学位课程', value: record.degreeCourse ? '是' : '否'),
              if (record.hasRemark)
                _DetailRow(label: '成绩备注', value: record.remark),
              if (record.invalid) _DetailRow(label: '成绩状态', value: '已作废'),
            ],
          ),
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

Color _gradeColor(BuildContext context, GradeRecord record) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (!record.passed) return scheme.error;
  final score = record.score;
  if (score != null && score >= 90) {
    return dark ? const Color(0xFFFFCF5A) : const Color(0xFF9A6B00);
  }
  return dark ? const Color(0xFF64D8B0) : const Color(0xFF0F8A66);
}

String _shortTermLabel(GradeTerm term) {
  const names = {1: '第1学期', 2: '第2学期', 3: '第3学期'};
  return '${term.academicYear} ${names[term.semesterNumber] ?? '第${term.semester}学期'}';
}

String _number(double value, int digits) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(digits);
}
