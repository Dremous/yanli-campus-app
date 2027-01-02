import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:yanli_campus/jwxt/parsers.dart';
import 'package:yanli_campus/models/demo_data.dart';
import 'package:yanli_campus/models/models.dart';

void main() {
  final fixture = File('test/fixtures/schedule.html').readAsStringSync();
  final jsonFixture = File('test/fixtures/schedule_v9.json').readAsStringSync();

  test('课表：星期表头、节次时间与课程字段', () {
    final data = parseSchedule(fixture);
    expect(data.days.length, 7);
    expect(data.sections.length, 6);
    expect(data.sections.first.start, '08:00');
    expect(data.sections.first.end, '08:45');
    expect(data.empty, isFalse);

    final math = data.courses.firstWhere((c) => c.name == '高等数学A(1)');
    expect(math.day, 1);
    expect(math.startSection, 1);
    expect(math.endSection, 2);
    expect(math.teacher, '张伟');
    expect(math.room, '4号教学楼A301');
    expect(math.weeks, List.generate(16, (i) => i + 1));

    final english = data.courses.where((c) => c.name == '大学英语').toList();
    expect(english.length, 2, reason: '同一单元格内不同周次的两门课应拆成两条');

    final cs = data.courses.firstWhere((c) => c.name == '程序设计基础');
    expect(cs.day, 2);
    expect(cs.startSection, 2);
    expect(cs.endSection, 3);
    expect(cs.teacher, '王强');
  });

  test('课表 V9：JSON 接口、单双周与姓名', () {
    final data = parseScheduleJson(jsonFixture);
    expect(data, isNotNull);
    expect(data!.studentName, '测试同学');
    expect(data.studentId, '2024000001');
    expect(data.studentProfile?.college, '信息工程学院');
    expect(data.studentProfile?.major, '测试专业');
    expect(data.studentProfile?.className, '计科 2301 班');
    expect(data.studentProfile?.gender, '男');
    expect(data.studentProfile?.gradeYear, '2023');
    expect(data.studentProfile?.studentStatus, '在籍');
    expect(data.sections.length, 12);
    expect(data.empty, isFalse);

    final ai = data.courses.firstWhere(
      (c) => c.name == '人工智能前沿技术' && c.startSection == 5,
    );
    expect(ai.day, 1);
    expect(ai.endSection, 6);
    expect(ai.teacher, '张老师');
    expect(ai.room, '文二教503');
    expect(ai.weeks, [1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16]);

    final hci = data.courses.firstWhere((c) => c.name == '人机交互技术');
    expect(hci.day, 2);
    expect(hci.weeks, [2, 4, 6, 8, 10, 12, 14, 16]);
  });

  test('课表 V9：空课表是合法结果', () {
    final data = parseScheduleJson(
      '{"xsxx":{"XM":"测试同学","XH":"2024000001"},"kbList":[]}',
    );
    expect(data, isNotNull);
    expect(data!.empty, isTrue);
    expect(data.warning, isNotEmpty);
  });

  test('学期下拉：V9 学年/学期合并', () {
    const html = '''
      <select id="xnm"><option value="2027">2027-2028</option><option value="2026" selected>2026-2027</option><option value="2025">2025-2026</option><option value="2024">2024-2025</option></select>
      <select id="xqm"><option value="3" selected>1</option><option value="12">2</option><option value="16">3</option></select>''';
    final semesters = parseSemestersV9(html_parser.parse(html), now: DateTime(2026, 11, 30));
    expect(semesters.length, 5);
    expect(semesters.where((s) => s.selected).single.value, '2026|3');
    expect(semesters.where((s) => s.selected).single.label, '2026-2027 第1学期');
    expect(semesters.any((s) => s.value == '2024|3'), isTrue);
    expect(semesters.any((s) => s.value == '2026|12'), isFalse);
    expect(semesters.any((s) => s.value == '2027|3'), isFalse);
    expect(semesters.any((s) => s.label.contains('第3学期')), isFalse);
  });

  test('课表：页面残留旧学期时仍保留到当前学期', () {
    final html = '''
      <select id="xnm"><option value="2027">2027-2028</option><option value="2026">2026-2027</option><option value="2025">2025-2026</option><option value="2024" selected>2024-2025</option></select>
      <select id="xqm"><option value="3" selected>1</option><option value="12">2</option><option value="16">3</option></select>''';
    final semesters = parseSemestersV9(
      html_parser.parse(html),
      now: DateTime(2026, 11, 30),
    );
    expect(semesters.length, 5);
    expect(semesters.any((s) => s.value == '2026|3'), isTrue);
    expect(semesters.where((s) => s.selected).single.value, '2024|3');
    expect(semesters.any((s) => s.value == '2026|12'), isFalse);
  });

  test('课表：空表返回 empty 标记', () {
    final data = parseSchedule(
      '<html><body><table><tr><td>暂无数据</td></tr></table></body></html>',
    );
    expect(data.empty, isTrue);
    expect(data.warning, isNotEmpty);
  });

  test('周次展开：区间、逗号、单周', () {
    expect(expandWeeks('1-8周'), List.generate(8, (i) => i + 1));
    expect(expandWeeks('1-4,8,10-12周'), [1, 2, 3, 4, 8, 10, 11, 12]);
    expect(expandWeeks('第3周'), [3]);
    expect(expandWeeks('2-16周(双)'), [2, 4, 6, 8, 10, 12, 14, 16]);
    expect(expandWeeks('1-15周(单)'), [1, 3, 5, 7, 9, 11, 13, 15]);
    expect(expandWeeks('周一第1,2节'), isNull);
  });

  test('课表：首列是上午/下午合并列时仍能定位节次', () {
    const html = '''
    <table id="kbtable">
      <tr><td colspan="2">时间</td><td>星期一</td><td>星期二</td><td>星期三</td><td>星期四</td><td>星期五</td><td>星期六</td><td>星期日</td></tr>
      <tr><td rowspan="2">上午</td><td>第1节<br>08:00-08:45</td><td></td><td></td><td></td><td></td><td></td><td></td><td></td></tr>
      <tr><td>第2节<br>08:50-09:35</td><td></td><td rowspan="2"><div class="kbcontent1">数据结构<br>3-14周<br>第2,3节<br>信息楼D201<br>刘洋</div></td><td></td><td></td><td></td><td></td><td></td></tr>
      <tr><td>第3节<br>09:50-10:35</td><td></td><td></td><td></td><td></td><td></td><td></td><td></td></tr>
    </table>''';
    final data = parseSchedule(html);
    expect(data.sections.length, 3);
    final c = data.courses.firstWhere((x) => x.name == '数据结构');
    expect(c.day, 2);
    expect(c.startSection, 2);
    expect(c.endSection, 3);
  });

  test('校历：表格型保留行列', () {
    const html = '''
      <html><head><title>2025-2026学年第一学期校历</title></head><body>
      <table class="table">
        <tr><td>周次</td><td>周一</td><td>周二</td><td>周三</td><td>周四</td><td>周五</td><td>周六</td><td>周日</td></tr>
        <tr><td>第1周</td><td>2025-09-01</td><td>09-02</td><td>09-03</td><td>09-04</td><td>09-05</td><td>09-06</td><td>09-07</td></tr>
        <tr><td>第2周</td><td>2025-09-08</td><td>09-09</td><td>09-10</td><td>09-11</td><td>09-12</td><td>09-13</td><td>09-14</td></tr>
      </table></body></html>''';
    final data = parseCalendarPage(
      html,
      'https://jwxt.yitsd.edu.cn/jwglxt/xlcx/xlcx_cxXl.html',
    );
    expect(data, isNotNull);
    expect(data!.kind.name, 'table');
    expect(data.columns.first, '周次');
    expect(data.rows.length, 2);
    expect(data.title, contains('校历'));
  });

  test('校历：404 维护页不会被误判为图片', () {
    const html =
        '<html><head><title>系统维护页面</title></head><body><img src="/jwglxt/images/404.png"></body></html>';
    final data = parseCalendarPage(
      html,
      'https://jwxt.yitsd.edu.cn/jwglxt/xlcx/xlcx_cxXl.html',
    );
    expect(data, isNull);
  });

  test('校历：图片型返回绝对地址', () {
    const html =
        '<html><body><div class="panel"><img src="../../xtgl/xl.jpg" width="1200" height="800"></div></body></html>';
    final data = parseCalendarPage(
      html,
      'https://jwxt.yitsd.edu.cn/jwglxt/xlcx/xl_cxXl.html',
    );
    expect(data!.kind.name, 'image');
    expect(data.remoteUrl, 'https://jwxt.yitsd.edu.cn/xtgl/xl.jpg');
  });

  test('开学日期：多学期取距今最近的有效学期', () {
    final cal = DemoData.calendar();
    expect(detectTermStart(cal, now: DateTime(2026, 11, 29)), isNotNull);
  });

  test('演示数据：10 门课 / 20 周 / 第 11 周', () {
    final s = DemoData.schedule();
    final c = DemoData.calendar();
    expect(s.courses.length, 10);
    expect(c.rows.length, 20);
    expect(s.currentWeek, 11);
    expect(
      s.courses.where((x) => x.name == '数据结构').single.weeks,
      List.generate(12, (i) => i + 3),
    );
  });

  group('成绩 JSON', () {
    final gradeFixture = File('test/fixtures/grades_v9.json')
        .readAsStringSync();

    test('解析 records、学期与字段', () {
      final data = parseGradesJson(gradeFixture);
      expect(data, isNotNull);
      expect(data!.records.length, 6);
      expect(data.totalCount, 6);
      expect(data.termCount, 3);
      expect(data.terms.first.academicYear, '2025-2026');
      expect(data.terms.first.semester, '2');

      final db = data.records.firstWhere((r) => r.courseCode == 'DEMO0831');
      expect(db.courseName, '数据库原理及应用');
      expect(db.credits, 3);
      expect(db.score, 94);
      expect(db.scoreText, '94');
      expect(db.gradePoint, 4.4);
      expect(db.passed, isTrue);
      expect(db.teacher, '测试教师甲');
    });

    test('失败、缺考、定性成绩与重修标记', () {
      final data = parseGradesJson(gradeFixture)!;
      final failed = data.records.firstWhere(
        (r) => r.courseCode == 'DEMO1311' && r.score == 37,
      );
      expect(failed.passed, isFalse);
      expect(failed.remark, '缺考');
      expect(failed.isFailed, isTrue);

      final retake = data.records.firstWhere(
        (r) => r.courseCode == 'DEMO1311' && r.score == 68,
      );
      expect(retake.passed, isTrue);
      expect(retake.isRetake, isTrue);
      expect(retake.degreeCourse, isTrue);

      final good = data.records.firstWhere((r) => r.courseName == '入学教育');
      expect(good.scoreText, '良好');
      expect(good.score, 85);
      expect(good.passed, isTrue);
      expect(good.credits, 0);
    });

    test('否定表述与备注优先判为未通过', () {
      GradeRecord record(String scoreText, {double? score, String remark = ''}) {
        return GradeRecord(
          key: '$scoreText|$remark',
          academicYear: '2025-2026',
          semester: '2',
          courseName: '测试课程',
          scoreText: scoreText,
          score: score,
          remark: remark,
        );
      }

      for (final text in ['不及格', '不合格', '未通过', '不通过']) {
        expect(record(text, score: 80).passed, isFalse, reason: text);
      }
      expect(record('合格', score: 60, remark: '缺考').passed, isFalse);
      expect(record('82', score: 82, remark: '违纪').passed, isFalse);
      expect(record('优秀', score: 90, remark: '舞弊').passed, isFalse);
      expect(record('及格', score: 60).passed, isTrue);
      expect(record('59', score: 59).passed, isFalse);
    });

    test('按课程取最佳成绩统计，重复修读不重复计学分', () {
      final data = parseGradesJson(gradeFixture)!;
      expect(data.uniqueCourseCount, 5);
      expect(data.passedCourseCount, 5);
      expect(data.earnedCredits, 14);
      expect(data.averageScore, closeTo(77.642, 0.01));
      expect(data.averageGradePoint, closeTo(2.764, 0.01));
    });

    test('空成绩与错误页面', () {
      final empty = parseGradesJson(
        '{"totalResult":0,"currentPage":1,"items":[]}',
      );
      expect(empty, isNotNull);
      expect(empty!.empty, isTrue);
      expect(empty.totalCount, 0);

      expect(parseGradesJson('<html>登录页</html>'), isNull);
      expect(parseGradesJson('{"items": null}'), isNull);
    });
  });
}
