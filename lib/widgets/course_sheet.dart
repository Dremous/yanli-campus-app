import 'package:material_ui/material_ui.dart';

import '../models/models.dart';

Future<void> showCourseSheet(
  BuildContext context, {
  required Course course,
  required Color color,
  required List<Section> sections,
}) {
  final dayLabels = const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  final day = course.day >= 1 && course.day <= 7
      ? dayLabels[course.day - 1]
      : '';
  final start =
      course.startSection >= 1 && course.startSection <= sections.length
      ? sections[course.startSection - 1]
      : null;
  final end = course.endSection >= 1 && course.endSection <= sections.length
      ? sections[course.endSection - 1]
      : null;
  final time = start == null
      ? ''
      : (start.start.isEmpty
            ? ''
            : '${start.start}${end != null && end.end.isNotEmpty ? '-${end.end}' : ''}');

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            4,
            22,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 6,
                      height: 46,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$day · 第 ${course.startSection}-${course.endSection} 节'
                            '${time.isEmpty ? '' : ' · $time'}',
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurface.withValues(alpha: 0.58),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (course.weekText.isNotEmpty)
                      _Tag(text: course.weekText, color: color),
                    if (course.teacher.isNotEmpty)
                      _Tag(
                        text: course.teacher,
                        color: color,
                        icon: Icons.person_outline,
                      ),
                    if (course.room.isNotEmpty)
                      _Tag(
                        text: course.room,
                        color: color,
                        icon: Icons.place_outlined,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                const SizedBox(height: 12),
                _InfoRow(
                  label: '时间',
                  value:
                      '$day 第 ${course.startSection}-${course.endSection} 节${time.isEmpty ? '' : '（$time）'}',
                ),
                _InfoRow(
                  label: '周次',
                  value: course.weekText.isEmpty ? '未标注' : course.weekText,
                ),
                _InfoRow(
                  label: '教师',
                  value: course.teacher.isEmpty ? '未标注' : course.teacher,
                ),
                _InfoRow(
                  label: '地点',
                  value: course.room.isEmpty ? '未标注' : course.room,
                ),
                const SizedBox(height: 12),
                Theme(
                  data: Theme.of(ctx)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    title: Text(
                      '原始信息',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          course.raw,
                          style: const TextStyle(fontSize: 12, height: 1.7),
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

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 7, 5, 10, 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
