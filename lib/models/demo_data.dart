import '../core/term.dart';
import '../models/models.dart';

class DemoData {
  static const _sectionTimes = [
    ['08:00', '08:45'],
    ['08:50', '09:35'],
    ['09:50', '10:35'],
    ['10:40', '11:25'],
    ['13:30', '14:15'],
    ['14:20', '15:05'],
    ['15:20', '16:05'],
    ['16:10', '16:55'],
    ['18:30', '19:15'],
    ['19:20', '20:05'],
    ['20:10', '20:55'],
    ['21:00', '21:45'],
  ];

  static const _raw = [
    ['高等数学A(1)', '张伟', '4号教学楼A301', 1, 1, 2, '1-16周', 0],
    ['大学英语', '李娜', '外语楼B203', 1, 3, 4, '1-16周', 1],
    ['程序设计基础', '王强', '信息楼C405', 2, 2, 3, '1-16周', 2],
    ['数据结构', '刘洋', '信息楼D201', 2, 5, 6, '3-14周', 3],
    ['线性代数', '赵敏', '4号教学楼A205', 3, 1, 2, '1-16周', 4],
    ['大学体育', '陈刚', '体育馆', 3, 7, 8, '1-16周', 5],
    ['大学物理', '孙丽', '5号教学楼B101', 4, 1, 2, '1-16周', 6],
    ['思想道德与法治', '周涛', '3号教学楼201', 4, 9, 10, '1-16周', 7],
    ['操作系统', '吴敏', '信息楼D302', 5, 3, 4, '1-16周', 2],
    ['英语视听说', '李娜', '语音室E101', 5, 5, 6, '9-16周', 1],
  ];

  static Profile get profile => const Profile(
    xh: '演示账号',
    xm: '演示同学',
    demo: true,
    gender: '男',
    college: '信息工程学院',
    major: '计算机科学与技术',
    className: '计科 2301 班',
    gradeYear: '2023',
    enrollmentDate: '2023-09-01',
    studentStatus: '在籍',
  );

  static DateTime get _termStart =>
      mondayOf(DateTime.now()).subtract(const Duration(days: 70));

  static List<int> _expandWeeks(String text) {
    final m = RegExp(r'(\d+)-(\d+)').firstMatch(text);
    if (m == null) return const [];
    final from = int.parse(m.group(1)!);
    final to = int.parse(m.group(2)!);
    return [for (var i = from; i <= to; i++) i];
  }

  static ScheduleData schedule({String? semester}) {
    final value = semester ?? '2026-2027-1';
    final semesters = [
      Semester(
        value: '2026-2027-1',
        label: '2026-2027学年第一学期',
        selected: value == '2026-2027-1',
      ),
      Semester(
        value: '2025-2026-2',
        label: '2025-2026学年第二学期',
        selected: value == '2025-2026-2',
      ),
      Semester(
        value: '2025-2026-1',
        label: '2025-2026学年第一学期',
        selected: value == '2025-2026-1',
      ),
    ];
    final current = semesters.firstWhere(
      (s) => s.selected,
      orElse: () => semesters.first,
    );

    return ScheduleData(
      semesters: semesters,
      currentSemester: current,
      days: const [
        DayInfo(index: 1, label: '周一', short: '一'),
        DayInfo(index: 2, label: '周二', short: '二'),
        DayInfo(index: 3, label: '周三', short: '三'),
        DayInfo(index: 4, label: '周四', short: '四'),
        DayInfo(index: 5, label: '周五', short: '五'),
        DayInfo(index: 6, label: '周六', short: '六'),
        DayInfo(index: 7, label: '周日', short: '日'),
      ],
      sections: [
        for (var i = 0; i < _sectionTimes.length; i++)
          Section(
            index: i + 1,
            label: '第${i + 1}节',
            start: _sectionTimes[i][0],
            end: _sectionTimes[i][1],
          ),
      ],
      courses: [
        for (var i = 0; i < _raw.length; i++)
          Course(
            id: 'demo-${i + 1}',
            name: _raw[i][0] as String,
            teacher: _raw[i][1] as String,
            room: _raw[i][2] as String,
            day: _raw[i][3] as int,
            startSection: _raw[i][4] as int,
            endSection: _raw[i][5] as int,
            span: (_raw[i][5] as int) - (_raw[i][4] as int) + 1,
            weekText: _raw[i][6] as String,
            weeks: _expandWeeks(_raw[i][6] as String),
            color: _raw[i][7] as int,
            raw:
                '${_raw[i][0]}\n${_raw[i][6]}\n第${_raw[i][4]}节\n${_raw[i][2]}\n${_raw[i][1]}',
          ),
      ],
      empty: false,
      warning: '',
      termStartDate: formatDate(_termStart),
      currentWeek: 11,
      fetchedAt: DateTime.now(),
      profile: profile,
      demo: true,
    );
  }

  static CalendarData calendar() {
    final rows = <List<String>>[
      const ['周次', '周一', '周二', '周三', '周四', '周五', '周六', '周日'],
    ];
    for (var w = 1; w <= 20; w++) {
      final row = <String>['第$w周'];
      for (var d = 1; d <= 7; d++) {
        row.add(formatDate(dateOfWeek(_termStart, w, d)));
      }
      rows.add(row);
    }
    return CalendarData(
      kind: CalendarKind.table,
      title: '2026-2027学年第一学期校历（演示）',
      columns: rows.first,
      rows: rows.sublist(1),
      termStartDate: formatDate(_termStart),
      demo: true,
    );
  }

  static GradeData grades() {
    final records = <GradeRecord>[
      const GradeRecord(
        key: 'demo-g-1',
        academicYear: '2025-2026',
        semester: '2',
        courseCode: 'DEMO0831',
        courseName: '数据库原理及应用',
        courseType: '必修',
        credits: 3,
        scoreText: '94',
        score: 94,
        gradePoint: 4.4,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师A',
        degreeCourse: true,
      ),
      const GradeRecord(
        key: 'demo-g-2',
        academicYear: '2025-2026',
        semester: '2',
        courseCode: 'DEMO0832',
        courseName: '机器学习及应用',
        courseType: '必修',
        credits: 3,
        scoreText: '82',
        score: 82,
        gradePoint: 3.2,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师B',
      ),
      const GradeRecord(
        key: 'demo-g-3',
        academicYear: '2025-2026',
        semester: '2',
        courseCode: 'DEMO0833',
        courseName: '云计算与大数据技术',
        courseType: '必修',
        credits: 3,
        scoreText: '73',
        score: 73,
        gradePoint: 2.3,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师C',
      ),
      const GradeRecord(
        key: 'demo-g-4',
        academicYear: '2025-2026',
        semester: '2',
        courseCode: 'DEMO0861',
        courseName: '数据库课程设计',
        courseType: '必修',
        credits: 1,
        scoreText: '87',
        score: 87,
        gradePoint: 3.7,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师A',
      ),
      const GradeRecord(
        key: 'demo-g-5',
        academicYear: '2025-2026',
        semester: '2',
        courseCode: 'DEMO0211',
        courseName: '大学英语（2-2）',
        courseType: '必修',
        credits: 4,
        scoreText: '76',
        score: 76,
        gradePoint: 2.6,
        examType: '重修',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师D',
      ),
      const GradeRecord(
        key: 'demo-g-6',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO0834',
        courseName: 'Python程序设计',
        courseType: '必修',
        credits: 3,
        scoreText: '79',
        score: 79,
        gradePoint: 2.9,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师E',
      ),
      const GradeRecord(
        key: 'demo-g-7',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO1311',
        courseName: '线性代数D1',
        courseType: '必修',
        credits: 3,
        scoreText: '90',
        score: 90,
        gradePoint: 4.0,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师F',
      ),
      const GradeRecord(
        key: 'demo-g-8',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO0835',
        courseName: '数据结构',
        courseType: '必修',
        credits: 3.5,
        scoreText: '85',
        score: 85,
        gradePoint: 3.5,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师G',
      ),
      const GradeRecord(
        key: 'demo-g-9',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO0836',
        courseName: 'Web前端开发技术',
        courseType: '必修',
        credits: 3,
        scoreText: '98',
        score: 98,
        gradePoint: 4.8,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师H',
      ),
      const GradeRecord(
        key: 'demo-g-10',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO0837',
        courseName: 'Linux技术应用',
        courseType: '必修',
        credits: 3,
        scoreText: '87',
        score: 87,
        gradePoint: 3.7,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师I',
      ),
      const GradeRecord(
        key: 'demo-g-11',
        academicYear: '2024-2025',
        semester: '2',
        courseCode: 'DEMO0211',
        courseName: '大学英语（2-2）',
        courseType: '必修',
        credits: 4,
        scoreText: '58',
        score: 58,
        gradePoint: 0,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专科',
        teacher: '演示教师D',
      ),
      const GradeRecord(
        key: 'demo-g-12',
        academicYear: '2025-2026',
        semester: '1',
        courseCode: 'DEMO3211',
        courseName: '入学教育',
        courseType: '必修',
        credits: 0,
        scoreText: '良好',
        score: 85,
        gradePoint: 3.5,
        examType: '正常',
        courseAttribute: '主修',
        courseCategory: '专业基础课',
        teacher: '演示教师J',
      ),
    ];
    return GradeData(
      records: records,
      totalCount: records.length,
      fetchedAt: DateTime.now(),
      demo: true,
    );
  }
}
