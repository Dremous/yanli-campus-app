import 'package:material_ui/material_ui.dart';

import '../core/study_plan_store.dart';
import '../jwxt/errors.dart';
import '../models/models.dart';

class GradesView extends StatefulWidget {
  const GradesView({
    super.key,
    required this.data,
    required this.loading,
    required this.error,
    required this.onRefresh,
    this.loadRequirement,
    this.username = '',
    this.persistPlan = true,
  });

  final GradeData? data;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;

  /// 从教务「学生学业情况」读取毕业总学分；为空或演示模式时保留手动值。
  final Future<GraduationRequirement?> Function()? loadRequirement;

  /// 当前账号学号，用于隔离学业规划设置。
  final String username;

  /// 关闭自动登录或演示模式下不读取、不写入本机学业规划设置。
  final bool persistPlan;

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
                                  style: const TextStyle(
                                    fontSize: 20,
                                    height: 1.3,
                                    fontWeight: FontWeight.w800,
                                  ),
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
                      _StudyPlanCard(
                        data: data,
                        loadRequirement: widget.loadRequirement,
                        username: widget.username,
                        persistPlan: widget.persistPlan,
                      ),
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

enum _PlanMetric { gpa, score }

class _StudyPlanCard extends StatefulWidget {
  const _StudyPlanCard({
    required this.data,
    this.loadRequirement,
    required this.username,
    required this.persistPlan,
  });

  final GradeData data;
  final Future<GraduationRequirement?> Function()? loadRequirement;
  final String username;
  final bool persistPlan;

  @override
  State<_StudyPlanCard> createState() => _StudyPlanCardState();
}

class _StudyPlanCardState extends State<_StudyPlanCard> {
  double _targetCredits = StudyPlanSettings.defaults.targetCredits;
  double _targetGpa = StudyPlanSettings.defaults.targetGpa;
  double _targetScore = StudyPlanSettings.defaults.targetScore;
  double? _schoolCredits;
  DateTime? _schoolCreditsAt;
  bool _creditsManual = false;
  bool _loadingCredits = false;
  String? _creditsError;
  _PlanMetric _metric = _PlanMetric.gpa;
  bool _targetValid = true;
  final _targetController = TextEditingController();

  bool get _canPersist =>
      !widget.data.demo && widget.persistPlan && widget.username.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _targetController.text = _formatTarget(_targetGpa);
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    // 演示模式或关闭自动登录时始终使用默认目标，不读写本机设置。
    if (!_canPersist) return;
    final settings = await StudyPlanStore.read(widget.username);
    if (!mounted) return;
    setState(() {
      _targetCredits = settings.targetCredits;
      _targetGpa = settings.targetGpa;
      _targetScore = settings.targetScore;
      _schoolCredits = settings.schoolCredits;
      _schoolCreditsAt = settings.schoolCreditsAt;
      _creditsManual = settings.creditsManual;
    });
    _targetController.text = _formatTarget(
      _metric == _PlanMetric.gpa ? _targetGpa : _targetScore,
    );
    await _syncCreditsIfNeeded();
  }

  /// 本地缓存超过一周或从未读取过时，自动从教务同步一次。
  Future<void> _syncCreditsIfNeeded() async {
    if (widget.loadRequirement == null || !_canPersist) return;
    final at = _schoolCreditsAt;
    final stale =
        _schoolCredits == null ||
        at == null ||
        DateTime.now().difference(at) > const Duration(days: 7);
    if (!stale) return;
    await _refreshCredits(silent: true);
  }

  Future<void> _refreshCredits({bool silent = false}) async {
    final loader = widget.loadRequirement;
    if (loader == null || _loadingCredits || widget.data.demo) return;
    setState(() {
      _loadingCredits = true;
      _creditsError = null;
    });
    try {
      final requirement = await loader();
      if (!mounted) return;
      if (requirement == null || !requirement.valid) {
        setState(() {
          _loadingCredits = false;
          if (!silent) _creditsError = '教务未返回有效的培养方案总学分';
        });
        return;
      }
      if (_canPersist) {
        await StudyPlanStore.saveSchoolCredits(
          widget.username,
          requirement.totalCredits,
        );
      }
      final apply = !_creditsManual;
      if (apply && _canPersist) {
        await StudyPlanStore.saveTargetCredits(
          widget.username,
          requirement.totalCredits,
        );
      }
      if (!mounted) return;
      setState(() {
        _schoolCredits = requirement.totalCredits;
        _schoolCreditsAt = requirement.fetchedAt;
        _loadingCredits = false;
        if (apply) _targetCredits = requirement.totalCredits;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCredits = false;
        if (!silent) {
          _creditsError = error is JwxtException ? error.message : '$error';
        }
      });
    }
  }

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  String _formatTarget(double value) {
    return _metric == _PlanMetric.gpa
        ? value.toStringAsFixed(2)
        : value.toStringAsFixed(1);
  }

  void _selectMetric(_PlanMetric metric) {
    if (metric == _metric) return;
    setState(() {
      _metric = metric;
      _targetValid = true;
    });
    _targetController.text = _formatTarget(
      metric == _PlanMetric.gpa ? _targetGpa : _targetScore,
    );
  }

  void _onTargetChanged(String value) {
    final parsed = double.tryParse(value.trim());
    final max = _metric == _PlanMetric.gpa ? 5.0 : 100.0;
    if (parsed == null || parsed < 0 || parsed > max) {
      setState(() => _targetValid = false);
      return;
    }
    final target = parsed;
    setState(() {
      _targetValid = true;
      if (_metric == _PlanMetric.gpa) {
        _targetGpa = target;
      } else {
        _targetScore = target;
      }
    });
    if (_canPersist) {
      if (_metric == _PlanMetric.gpa) {
        StudyPlanStore.saveTargetGpa(widget.username, target);
      } else {
        StudyPlanStore.saveTargetScore(widget.username, target);
      }
    }
  }

  Future<void> _editTargetCredits() async {
    var input = _number(_targetCredits, 1);
    final school = _schoolCredits;
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('设置毕业所需总学分'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: input,
              autofocus: true,
              onChanged: (value) => input = value,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: '毕业所需总学分',
                helperText: '默认取教务「学生学业情况」培养方案，可手动覆盖',
              ),
            ),
            if (school != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, school),
                icon: const Icon(Icons.sync, size: 16),
                label: Text('使用教务值 ${_number(school, 1)}'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(input.trim());
              if (value == null || value <= 0 || value > 400) return;
              Navigator.pop(ctx, value);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    final useSchool = school != null && (result - school).abs() < 0.0001;
    setState(() {
      _targetCredits = result;
      _creditsManual = !useSchool;
    });
    if (_canPersist) {
      await StudyPlanStore.saveTargetCredits(widget.username, result);
      await StudyPlanStore.saveCreditsManual(widget.username, !useSchool);
    }
  }

  GradeProjection _projection() {
    return _metric == _PlanMetric.gpa
        ? GradeProjection.gpa(
            widget.data,
            targetGpa: _targetGpa,
            targetCredits: _targetCredits,
          )
        : GradeProjection.score(
            widget.data,
            targetScore: _targetScore,
            targetCredits: _targetCredits,
          );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = widget.data;
    final earned = data.earnedCredits;
    final remaining = _targetCredits > earned
        ? _targetCredits - earned
        : 0.0;
    final completion = _targetCredits <= 0
        ? 0.0
        : (earned / _targetCredits).clamp(0.0, 1.0).toDouble();
    final failed = data.failedCourseCount;
    final failedDegree = data.failedDegreeCourseCount;
    final projection = _projection();
    final metricLabel = _metric == _PlanMetric.gpa ? '绩点' : '均分';
    final creditSource = _creditsManual
        ? '手动设置'
        : (_schoolCredits != null ? '教务培养方案' : '本机估算');
    final creditLabel = _creditsManual
        ? '手动值'
        : (_schoolCredits != null ? '教务值' : '本地值');
    final updatedAt = _schoolCreditsAt;
    final updatedLabel = _creditsManual || updatedAt == null
        ? ''
        : ' · ${updatedAt.month}-${updatedAt.day} 更新';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.flag_outlined, size: 18),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    '学业规划',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    creditSource,
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (widget.loadRequirement != null && !widget.data.demo)
                  IconButton(
                    tooltip: '从教务同步毕业总学分',
                    onPressed: _loadingCredits ? null : () => _refreshCredits(),
                    icon: _loadingCredits
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync, size: 18),
                  ),
                IconButton(
                  tooltip: '修改毕业所需总学分',
                  onPressed: _editTargetCredits,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              ],
            ),
            Text(
              '毕业所需 ${_number(_targetCredits, 1)} 学分 · $creditSource$updatedLabel',
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            if (_creditsError != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 13,
                    color: scheme.error.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '教务总学分读取失败：$_creditsError，当前使用$creditLabel',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.error.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadingCredits ? null : () => _refreshCredits(),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _PlanStat(
                    label: '已获学分',
                    value: _number(earned, 1),
                  ),
                ),
                Expanded(
                  child: _PlanStat(
                    label: '待修学分',
                    value: _number(remaining, 1),
                  ),
                ),
                Expanded(
                  child: _PlanStat(
                    label: '完成度',
                    value: '${(completion * 100).toStringAsFixed(0)}%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: completion,
                minHeight: 7,
                backgroundColor: scheme.primary.withValues(alpha: 0.1),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: (failed > 0 ? scheme.error : scheme.primary)
                    .withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    failed > 0
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    size: 18,
                    color: failed > 0 ? scheme.error : scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _warningText(
                        failed: failed,
                        failedDegree: failedDegree,
                        remaining: remaining,
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: failed > 0
                            ? scheme.error
                            : scheme.onSurface.withValues(alpha: 0.68),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.trending_up_outlined, size: 18),
                SizedBox(width: 7),
                Text(
                  '目标绩点 / 均分计算器',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('目标绩点'),
                  selected: _metric == _PlanMetric.gpa,
                  onSelected: (_) => _selectMetric(_PlanMetric.gpa),
                  showCheckmark: false,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('目标均分'),
                  selected: _metric == _PlanMetric.score,
                  onSelected: (_) => _selectMetric(_PlanMetric.score),
                  showCheckmark: false,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 138,
                  child: TextField(
                    controller: _targetController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: _onTargetChanged,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: '目标$metricLabel',
                      suffixText: _metric == _PlanMetric.gpa ? 'GPA' : '分',
                      helperText: _metric == _PlanMetric.gpa
                          ? '0 – 5.00'
                          : '0 – 100',
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      '剩余 ${_number(remaining, 1)} 学分按目标总学分计算',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: scheme.onSurface.withValues(alpha: 0.52),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _projectionResult(
              context,
              projection,
              metricLabel,
              valid: _targetValid,
            ),
            const SizedBox(height: 8),
            Text(
              '按已通过课程的最佳成绩、学分加权估算，实际以教务处成绩单为准。',
              style: TextStyle(
                fontSize: 10.5,
                color: scheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _warningText({
    required int failed,
    required int failedDegree,
    required double remaining,
  }) {
    if (failedDegree > 0) {
      return '毕业预警：有 $failedDegree 门学位课未通过，建议优先安排重修。';
    }
    if (failed > 0) {
      return '毕业预警：有 $failed 门课程未通过，毕业前需完成重修或补考。';
    }
    if (remaining <= 0) {
      return '当前无未通过课程，已按目标总学分完成。';
    }
    return '当前无未通过课程；按目标总学分还差 ${_number(remaining, 1)} 学分。';
  }

  Widget _projectionResult(
    BuildContext context,
    GradeProjection projection,
    String metricLabel, {
    required bool valid,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!valid) {
      return _PlanResult(
        title: '请输入有效的目标$metricLabel',
        detail: _metric == _PlanMetric.gpa
            ? '目标绩点需在 0–5 之间'
            : '目标均分需在 0–100 之间',
        color: scheme.error,
      );
    }
    final current = _metric == _PlanMetric.gpa
        ? projection.currentValue.toStringAsFixed(2)
        : projection.currentValue.toStringAsFixed(1);
    final target = _metric == _PlanMetric.gpa
        ? projection.targetValue.toStringAsFixed(2)
        : projection.targetValue.toStringAsFixed(1);
    switch (projection.state) {
      case GradeProjectionState.achieved:
        return _PlanResult(
          title: '已达标',
          detail:
              '当前参考$metricLabel $current，已达到目标 $target；剩余 ${_number(projection.remainingCredits, 1)} 学分保持通过即可。',
          color: isDark ? const Color(0xFF64D8B0) : const Color(0xFF0F8A66),
        );
      case GradeProjectionState.possible:
        final required = _metric == _PlanMetric.gpa
            ? projection.requiredValue.toStringAsFixed(2)
            : projection.requiredValue.toStringAsFixed(1);
        return _PlanResult(
          title: '剩余 $metricLabel 需要 $required',
          detail:
              '当前参考$metricLabel $current；剩余 ${_number(projection.remainingCredits, 1)} 学分需平均达到 $required，才能把总$metricLabel拉到 $target。',
          color: scheme.primary,
        );
      case GradeProjectionState.impossible:
        return _PlanResult(
          title: '当前目标偏高',
          detail:
              '按剩余 ${_number(projection.remainingCredits, 1)} 学分计算，即使全部拿到最高${_metric == _PlanMetric.gpa ? ' 5.00 绩点' : ' 100 分'}，也达不到目标 $target。',
          color: scheme.error,
        );
      case GradeProjectionState.unavailable:
        return _PlanResult(
          title: '暂无可估算数据',
          detail: '当前没有可用于计算$metricLabel的已通过课程成绩。',
          color: scheme.onSurface.withValues(alpha: 0.55),
        );
    }
  }
}

class _PlanStat extends StatelessWidget {
  const _PlanStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: scheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }
}

class _PlanResult extends StatelessWidget {
  const _PlanResult({
    required this.title,
    required this.detail,
    required this.color,
  });

  final String title;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
        ],
      ),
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
