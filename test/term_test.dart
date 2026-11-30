import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/core/term.dart';

void main() {
  test('开学 9/1，11/29 属于第 13 周', () {
    expect(weekOfTerm(DateTime(2025, 9, 1), DateTime(2025, 11, 29)), 13);
  });

  test('第 13 周周六是 11/29', () {
    final d = dateOfWeek(DateTime(2025, 9, 1), 13, 6);
    expect(formatMd(d), '11/29');
  });

  test('早于开学日期返回第 1 周', () {
    expect(weekOfTerm(DateTime(2025, 9, 1), DateTime(2025, 8, 20)), 1);
  });
}
