DateTime? parseDate(String text) {
  final m = RegExp(r'(\d{4})\s*[-/年.]\s*(\d{1,2})\s*[-/月.]\s*(\d{1,2})')
      .firstMatch(text);
  if (m == null) return null;
  final y = int.tryParse(m.group(1)!);
  final mo = int.tryParse(m.group(2)!);
  final d = int.tryParse(m.group(3)!);
  if (y == null || mo == null || d == null) return null;
  final date = DateTime(y, mo, d);
  if (date.year != y || date.month != mo || date.day != d) return null;
  return date;
}

String formatDate(DateTime d) {
  String p(int n) => n < 10 ? '0$n' : '$n';
  return '${d.year}-${p(d.month)}-${p(d.day)}';
}

String formatMd(DateTime d) {
  String p(int n) => n < 10 ? '0$n' : '$n';
  return '${p(d.month)}/${p(d.day)}';
}

/// 开学日期所在周为第 1 周；早于开学日期按第 1 周处理。
int weekOfTerm(DateTime start, [DateTime? now]) {
  final today = now ?? DateTime.now();
  final a = DateTime(start.year, start.month, start.day);
  final b = DateTime(today.year, today.month, today.day);
  final days = b.difference(a).inDays;
  if (days < 0) return 1;
  return (days ~/ 7) + 1;
}

DateTime dateOfWeek(DateTime start, int week, int dayIndex) {
  return DateTime(
    start.year,
    start.month,
    start.day,
  ).add(Duration(days: (week - 1) * 7 + (dayIndex - 1)));
}

/// 周一为一周起点
DateTime mondayOf(DateTime date) {
  final d = DateTime(date.year, date.month, date.day);
  return d.subtract(Duration(days: d.weekday - 1));
}
