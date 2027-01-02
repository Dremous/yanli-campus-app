import 'package:material_ui/material_ui.dart';

import '../models/models.dart';

class CalendarView extends StatelessWidget {
  const CalendarView({
    super.key,
    required this.data,
    required this.loading,
    required this.error,
    required this.termStart,
    required this.currentWeek,
    required this.onRefresh,
    required this.semesters,
    this.semester,
    required this.onSemesterChanged,
  });

  final CalendarData? data;
  final bool loading;
  final String? error;
  final String termStart;
  final int currentWeek;
  final Future<void> Function() onRefresh;
  final List<Semester> semesters;
  final String? semester;
  final Future<void> Function(String semester) onSemesterChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final values = semesters.map((s) => s.value).toSet();
    final selected = values.contains(semester)
        ? semester
        : (semesters.isEmpty ? null : semesters.first.value);
    final selectedLabel = semesters
        .where((s) => s.value == selected)
        .map((s) => s.label)
        .toList();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: onRefresh,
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
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '校历',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    height: 1.3,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (data?.demo == true) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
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
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              currentWeek > 0
                                  ? '当前第 $currentWeek 周 · 教学日历'
                                  : (selectedLabel.isNotEmpty
                                        ? selectedLabel.first
                                        : '教学日历'),
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                            if (semesters.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(
                                    Icons.school_outlined,
                                    size: 17,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        isExpanded: true,
                                        value: selected,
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
                                        onChanged: loading
                                            ? null
                                            : (v) {
                                                if (v == null) return;
                                                onSemesterChanged(v);
                                              },
                                      ),
                                    ),
                                  ),
                                  if (loading)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 8),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '刷新',
                        onPressed: loading ? null : onRefresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loading && data == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 72),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (data == null)
                    _StatusCard(
                      title: error == null ? '还没有校历数据' : '校历加载失败',
                      message: error ?? '点击刷新从教务系统获取，之后打开直接使用本地缓存',
                      actionLabel: error == null ? '获取校历' : '重试',
                      onRetry: onRefresh,
                    )
                  else ...[
                    if (loading) const LinearProgressIndicator(minHeight: 2),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      _ErrorBanner(message: error!, onRetry: onRefresh),
                    ],
                    _buildContent(context, data!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, CalendarData data) {
    switch (data.kind) {
      case CalendarKind.table:
        return _TableView(data: data, currentWeek: currentWeek);
      case CalendarKind.image:
        return _ImageView(data: data);
      case CalendarKind.file:
        return _FileView(data: data);
    }
  }
}

class _TableView extends StatelessWidget {
  const _TableView({required this.data, required this.currentWeek});

  final CalendarData data;
  final int currentWeek;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (data.columns.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            data.title.isEmpty ? '校历暂无可用内容' : data.title,
            style: TextStyle(
              fontSize: 13.5,
              color: scheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (data.remoteUrl.contains('jiaowu.yitsd.edu.cn')) ...[
                  const SizedBox(height: 4),
                  Text(
                    '依据学校教务处公开校历整理 · 开学 ${data.termStartDate}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
                ],
                if (data.holidayDates.isNotEmpty ||
                    data.rows.any(_isVacationRow)) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_available_outlined,
                        size: 15,
                        color: Color(0xFF9A6B00),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '橙色日期 = 法定假期 · 琥珀行 = 寒暑假',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF9A6B00),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 22,
              horizontalMargin: 18,
              headingRowHeight: 40,
              dataRowMinHeight: 40,
              dataRowMaxHeight: 44,
              headingRowColor: WidgetStatePropertyAll(
                scheme.primary.withValues(alpha: dark ? 0.16 : 0.06),
              ),
              dividerThickness: 0.6,
              columns: [
                for (final column in data.columns)
                  DataColumn(
                    label: Text(
                      column,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
              ],
              rows: [
                for (var i = 0; i < data.rows.length; i++)
                  _calendarRow(context, data.rows[i]),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  DataRow _calendarRow(BuildContext context, List<String> row) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final current = _isCurrentWeek(row);
    final vacation = _isVacationRow(row);
    final hasHolidayText = _hasHolidayText(row);
    final rowColor = vacation
        ? const Color(0xFFFFF3D6).withValues(alpha: dark ? 0.18 : 0.70)
        : (current
              ? scheme.primary.withValues(alpha: dark ? 0.12 : 0.07)
              : null);
    final columnCount = data.columns.length;
    return DataRow(
      color: rowColor == null ? null : WidgetStatePropertyAll(rowColor),
      cells: [
        for (var c = 0; c < columnCount; c++)
          _calendarCell(
            context,
            c < row.length ? row[c] : '',
            c,
            current: current,
            hasHolidayText: hasHolidayText,
            dark: dark,
          ),
      ],
    );
  }

  DataCell _calendarCell(
    BuildContext context,
    String cell,
    int index, {
    required bool current,
    required bool hasHolidayText,
    required bool dark,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final holiday = index > 0 && data.holidayDates.contains(cell);
    final note = index == data.columns.length - 1 && hasHolidayText;
    final emphasized = holiday || note || (current && index == 0);
    final color = holiday || note
        ? (dark ? const Color(0xFFFFD180) : const Color(0xFF9A6B00))
        : (current && index == 0
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.72));
    final text = Text(
      cell,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
        color: color,
      ),
    );
    if (!holiday) return DataCell(text);
    return DataCell(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD180).withValues(alpha: dark ? 0.30 : 0.72),
          borderRadius: BorderRadius.circular(5),
        ),
        child: text,
      ),
    );
  }

  bool _hasHolidayText(List<String> row) {
    return row.any((cell) => RegExp(r'假期|寒假|暑假').hasMatch(cell));
  }

  bool _isVacationRow(List<String> row) {
    return row.any((cell) => RegExp(r'寒假|暑假').hasMatch(cell));
  }

  bool _isCurrentWeek(List<String> row) {
    if (currentWeek <= 0 || row.isEmpty) return false;
    final m = RegExp(r'第\s*(\d{1,2})\s*周').firstMatch(row.first);
    return m != null && int.tryParse(m.group(1)!) == currentWeek;
  }
}

class _ImageView extends StatelessWidget {
  const _ImageView({required this.data});

  final CalendarData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = data.imageBytes;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Text(
              data.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          if (bytes == null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.image_not_supported_outlined,
                    size: 40,
                    color: scheme.onSurface.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    data.remoteUrl.isEmpty
                        ? '校历图片地址为空'
                        : '图片未能加载，可尝试刷新或登录电脑端查看',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.62,
              ),
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _FileView extends StatelessWidget {
  const _FileView({required this.data});

  final CalendarData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            Icon(Icons.description_outlined, size: 48, color: scheme.primary),
            const SizedBox(height: 12),
            Text(
              data.filename.isEmpty ? '校历文件' : data.filename,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '教务系统返回的是附件。受登录态限制，附件需在已登录的浏览器中下载；\n'
              '可直接在电脑浏览器打开教务系统「校历」页面查看。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.message,
    required this.onRetry,
    this.title = '校历加载失败',
    this.actionLabel = '重试',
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          children: [
            Icon(
              Icons.calendar_month_outlined,
              size: 44,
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
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                onRetry();
              },
              child: Text(actionLabel),
            ),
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
          TextButton(
            onPressed: () {
              onRetry();
            },
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
