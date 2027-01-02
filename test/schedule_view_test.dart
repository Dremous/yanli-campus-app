import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yanli_campus/core/app_theme.dart';
import 'package:yanli_campus/core/term.dart';
import 'package:yanli_campus/models/models.dart';
import 'package:yanli_campus/pages/schedule_view.dart';

void main() {
  final now = DateTime.now();
  final current = currentAcademicSemester(now);
  final previous = Semester(
    value: '${current.academicYearStart - 1}|3',
    label: '${current.academicYearStart - 1}-${current.academicYearStart}学年第一学期',
  );
  final currentTermName = current.termNumber == 2 ? '第二学期' : '第一学期';
  final currentSemester = Semester(
    value: current.value,
    label:
        '${current.academicYearStart}-${current.academicYearStart + 1}学年$currentTermName',
  );
  final currentStart = formatDate(
    mondayOf(now).subtract(const Duration(days: 7)),
  );
  final previousStart = '${current.academicYearStart - 1}-09-01';

  ScheduleData scheduleFor(
    Semester selected,
    String termStart, {
    List<Section>? sections,
  }) {
    return ScheduleData(
      semesters: [currentSemester, previous],
      currentSemester: selected,
      days: const [DayInfo(index: 1, label: '周一', short: '一')],
      sections:
          sections ??
          const [Section(index: 1, label: '第1节', start: '08:00', end: '08:45')],
      courses: const [
        Course(
          id: 'c1',
          name: '测试课程',
          day: 1,
          startSection: 1,
          endSection: 1,
          span: 1,
          weeks: [1, 2, 3, 4, 5, 16],
          weekText: '1-16周',
          raw: '',
          color: 0,
        ),
      ],
      empty: false,
      warning: '',
      termStartDate: termStart,
      currentWeek: 0,
      fetchedAt: now,
      profile: const Profile(xh: 'test', xm: '测试同学'),
    );
  }

  Widget wrap(ScheduleData data, {String override = ''}) {
    return MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: ScheduleView(
          data: data,
          loading: false,
          error: null,
          termStartOverride: override,
          onLoad: ({String? semester}) async {},
          onRetry: () {},
        ),
      ),
    );
  }

  testWidgets('当前学期显示本周，切换历史学期后回到第 1 周且不显示本周', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrap(scheduleFor(currentSemester, currentStart)),
    );
    await tester.pumpAndSettle();
    expect(find.text('第 2 周'), findsOneWidget);
    expect(find.text('本周'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '5'));
    await tester.pumpAndSettle();
    expect(find.text('第 5 周'), findsOneWidget);
    expect(find.text('回到本周'), findsOneWidget);

    await tester.pumpWidget(wrap(scheduleFor(previous, previousStart)));
    await tester.pumpAndSettle();
    expect(find.text('第 1 周'), findsOneWidget);
    expect(find.text('本周'), findsNothing);
    expect(find.text('回到本周'), findsNothing);
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '1'),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('历史学期不受本学期的开学日期覆盖影响', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrap(
        scheduleFor(previous, previousStart),
        override: currentStart,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('第 1 周'), findsOneWidget);
    expect(find.text('本周'), findsNothing);
    expect(find.text('回到本周'), findsNothing);
    final expectedRange =
        '${formatMd(dateOfWeek(parseDate(previousStart)!, 1, 1))} - '
        '${formatMd(dateOfWeek(parseDate(previousStart)!, 1, 7))}';
    expect(find.text(expectedRange), findsOneWidget);
  });

  testWidgets('节次时间兼容单数字小时且不越界', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrap(
        scheduleFor(
          currentSemester,
          currentStart,
          sections: const [
            Section(index: 1, label: '第1节', start: '9:00', end: '9:45'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('09:00'), findsOneWidget);
  });
}
