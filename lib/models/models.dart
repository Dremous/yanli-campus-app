import 'dart:typed_data';

class Profile {
  const Profile({
    required this.xh,
    this.xm = '',
    this.demo = false,
    this.gender = '',
    this.college = '',
    this.major = '',
    this.className = '',
    this.gradeYear = '',
    this.enrollmentDate = '',
    this.studentStatus = '',
  });

  final String xh;
  final String xm;
  final bool demo;
  final String gender;
  final String college;
  final String major;
  final String className;
  final String gradeYear;
  final String enrollmentDate;
  final String studentStatus;

  String get displayName => xm.isNotEmpty ? xm : xh;

  bool get hasAcademicInfo =>
      gender.isNotEmpty ||
      college.isNotEmpty ||
      major.isNotEmpty ||
      className.isNotEmpty ||
      gradeYear.isNotEmpty ||
      enrollmentDate.isNotEmpty ||
      studentStatus.isNotEmpty;
}

class Semester {
  const Semester({
    required this.value,
    required this.label,
    this.selected = false,
  });

  final String value;
  final String label;
  final bool selected;

  /// 兼容两种学期写法：V9 的 `2026|3` 和旧页面的 `2024-2025-3`。
  int get termNumber {
    final clean = label.replaceAll(RegExp(r'\s+'), '');
    final numeric = RegExp(r'第?([123])学期$').firstMatch(clean);
    if (numeric != null) return int.parse(numeric.group(1)!);
    final chinese = RegExp(r'第?([一二三])学期$').firstMatch(clean);
    if (chinese != null) {
      switch (chinese.group(1)) {
        case '一':
          return 1;
        case '二':
          return 2;
        case '三':
          return 3;
      }
    }
    if (clean == '1' || clean == '2' || clean == '3') {
      return int.parse(clean);
    }

    final parts = value.split('|');
    if (parts.length == 2) {
      switch (parts.last) {
        case '3':
          return 1;
        case '12':
          return 2;
        case '16':
          return 3;
      }
      return 0;
    }
    final suffix = RegExp(r'-([123])$').firstMatch(value);
    if (suffix != null) return int.parse(suffix.group(1)!);
    return 0;
  }

  bool get isThirdTerm => termNumber == 3;

  /// 学年起始年份，如 `2026|3` 和 `2026-2027-3` 都返回 2026。
  int get academicYearStart {
    final parts = value.split('|');
    if (parts.length == 2) {
      final year = int.tryParse(parts.first);
      if (year != null) return year;
    }
    final match = RegExp(r'(\d{4})').firstMatch(value);
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  /// 第 1 学期排在学年第 1 位，第 2 学期排第 2 位。
  int get chronologicalIndex =>
      academicYearStart * 2 + (termNumber == 2 ? 1 : 0);

  bool isAfter(Semester other) => chronologicalIndex > other.chronologicalIndex;

  /// 是否为 [now] 所在的当前学期。
  bool isCurrentAt(DateTime now) {
    final current = currentAcademicSemester(now);
    return !isThirdTerm &&
        academicYearStart == current.academicYearStart &&
        termNumber == current.termNumber;
  }
}

/// 按当前日期推算应当处于的学期，用于过滤“未来学期”。
///
/// 8 月到次年 1 月算秋季学期，2 月到 7 月算春季学期；
/// 返回值只用于比较学期先后，不依赖教务页面里可能残留的旧选择。
Semester currentAcademicSemester(DateTime now) {
  final year = now.month >= 8 ? now.year : now.year - 1;
  final term = now.month >= 2 && now.month <= 7 ? 2 : 1;
  return Semester(
    value: '$year|${term == 1 ? '3' : '12'}',
    label: '$year-${year + 1} 第$term学期',
  );
}

class Section {
  const Section({
    required this.index,
    required this.label,
    this.start = '',
    this.end = '',
  });

  final int index;
  final String label;
  final String start;
  final String end;

  String get timeText => start.isEmpty ? '' : '$start-$end';
}

class DayInfo {
  const DayInfo({
    required this.index,
    required this.label,
    required this.short,
  });

  final int index;
  final String label;
  final String short;
}

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.day,
    required this.startSection,
    required this.endSection,
    required this.span,
    required this.weeks,
    required this.weekText,
    required this.raw,
    required this.color,
    this.teacher = '',
    this.room = '',
  });

  final String id;
  final String name;
  final int day;
  final int startSection;
  final int endSection;
  final int span;
  final List<int> weeks;
  final String weekText;
  final String raw;
  final int color;
  final String teacher;
  final String room;

  bool visibleInWeek(int week) => weeks.isEmpty || weeks.contains(week);
}

class ScheduleData {
  const ScheduleData({
    required this.semesters,
    required this.currentSemester,
    required this.days,
    required this.sections,
    required this.courses,
    required this.empty,
    required this.warning,
    required this.termStartDate,
    required this.currentWeek,
    required this.fetchedAt,
    this.profile,
    this.demo = false,
  });

  final List<Semester> semesters;
  final Semester? currentSemester;
  final List<DayInfo> days;
  final List<Section> sections;
  final List<Course> courses;
  final bool empty;
  final String warning;
  final String termStartDate;
  final int currentWeek;
  final DateTime fetchedAt;
  final Profile? profile;
  final bool demo;

  int get maxWeek => courses.fold<int>(
    20,
    (m, c) => c.weeks.isEmpty ? m : (c.weeks.last > m ? c.weeks.last : m),
  );
}

enum CalendarKind { table, image, file }

class CalendarData {
  const CalendarData({
    required this.kind,
    required this.title,
    this.columns = const [],
    this.rows = const [],
    this.remoteUrl = '',
    this.filename = '',
    this.imageBytes,
    this.termStartDate = '',
    this.holidayDates = const {},
    this.demo = false,
  });

  final CalendarKind kind;
  final String title;
  final List<String> columns;
  final List<List<String>> rows;
  final String remoteUrl;
  final String filename;
  final Uint8List? imageBytes;
  final String termStartDate;

  /// 需要高亮的法定假期日期，格式与表格日期列一致，如 `09-25`。
  final Set<String> holidayDates;
  final bool demo;

  CalendarData copyWith({
    Uint8List? imageBytes,
    String? termStartDate,
    String? remoteUrl,
    String? filename,
  }) {
    return CalendarData(
      kind: kind,
      title: title,
      columns: columns,
      rows: rows,
      remoteUrl: remoteUrl ?? this.remoteUrl,
      filename: filename ?? this.filename,
      imageBytes: imageBytes ?? this.imageBytes,
      termStartDate: termStartDate ?? this.termStartDate,
      holidayDates: holidayDates,
      demo: demo,
    );
  }
}

class GradeRecord {
  const GradeRecord({
    required this.key,
    required this.academicYear,
    required this.semester,
    required this.courseName,
    required this.scoreText,
    this.courseCode = '',
    this.courseType = '',
    this.credits = 0,
    this.score,
    this.gradePoint,
    this.remark = '',
    this.examType = '正常',
    this.courseAttribute = '',
    this.courseCategory = '',
    this.teacher = '',
    this.department = '',
    this.degreeCourse = false,
    this.invalid = false,
  });

  final String key;
  final String academicYear;
  final String semester;
  final String courseCode;
  final String courseName;
  final String courseType;
  final double credits;
  final String scoreText;
  final double? score;
  final double? gradePoint;
  final String remark;
  final String examType;
  final String courseAttribute;
  final String courseCategory;
  final String teacher;
  final String department;
  final bool degreeCourse;
  final bool invalid;

  String get termKey => '$academicYear|$semester';

  int get semesterNumber => int.tryParse(semester) ?? 0;

  String get termLabel {
    const names = {1: '第一学期', 2: '第二学期', 3: '第三学期'};
    final name = names[semesterNumber];
    if (name != null) return '$academicYear学年 $name';
    return academicYear;
  }

  bool get passed {
    if (invalid) return false;
    const failWords = [
      '不及格',
      '不合格',
      '未通过',
      '不通过',
      '缺考',
      '舞弊',
      '违纪',
    ];
    if (failWords.any(scoreText.contains) || failWords.any(remark.contains)) {
      return false;
    }
    const passWords = ['优秀', '良好', '中等', '合格', '及格', '通过'];
    if (passWords.any(scoreText.contains)) return true;
    return (score ?? 0) >= 60;
  }

  bool get isFailed => !passed;

  bool get isRetake {
    final text = examType.replaceAll(' ', '');
    return text.contains('重修');
  }

  bool get isMakeup {
    final text = examType.replaceAll(' ', '');
    return text.contains('补考');
  }

  bool get hasRemark => remark.isNotEmpty;

  String get creditsText {
    if (credits <= 0) return '0 学分';
    return '${credits == credits.roundToDouble() ? credits.toInt() : credits} 学分';
  }

  String get gradePointText {
    final g = gradePoint;
    if (g == null) return '—';
    return g.toStringAsFixed(2);
  }
}

class GradeTerm {
  const GradeTerm({
    required this.academicYear,
    required this.semester,
    required this.records,
  });

  final String academicYear;
  final String semester;
  final List<GradeRecord> records;

  String get termKey => '$academicYear|$semester';

  int get semesterNumber => int.tryParse(semester) ?? 0;

  int get sortKey {
    final year = int.tryParse(academicYear.split('-').first) ?? 0;
    return year * 10 + semesterNumber;
  }

  String get label {
    const names = {1: '第一学期', 2: '第二学期', 3: '第三学期'};
    return '$academicYear学年 ${names[semesterNumber] ?? '第$semester学期'}';
  }

  int get recordCount => records.length;

  List<GradeRecord> get passedRecords =>
      records.where((r) => r.passed && r.credits > 0).toList();

  double get averageScore {
    final valid = passedRecords.where((r) => r.score != null).toList();
    if (valid.isEmpty) return 0;
    final weight = valid.fold<double>(0, (sum, r) => sum + r.credits);
    if (weight <= 0) return 0;
    return valid.fold<double>(0, (sum, r) => sum + r.score! * r.credits) /
        weight;
  }

  double get averageGradePoint {
    final valid = passedRecords
        .where((r) => r.gradePoint != null && r.gradePoint! > 0)
        .toList();
    if (valid.isEmpty) return 0;
    final weight = valid.fold<double>(0, (sum, r) => sum + r.credits);
    if (weight <= 0) return 0;
    return valid.fold<double>(0, (sum, r) => sum + r.gradePoint! * r.credits) /
        weight;
  }
}

class GradeData {
  const GradeData({
    required this.records,
    required this.totalCount,
    required this.fetchedAt,
    this.warning = '',
    this.demo = false,
  });

  final List<GradeRecord> records;
  final int totalCount;
  final DateTime fetchedAt;
  final String warning;
  final bool demo;

  bool get empty => records.isEmpty;

  List<GradeTerm> get terms {
    final grouped = <String, List<GradeRecord>>{};
    for (final record in records) {
      grouped.putIfAbsent(record.termKey, () => []).add(record);
    }
    final out = <GradeTerm>[];
    for (final entry in grouped.entries) {
      final rows = entry.value.toList()
        ..sort((a, b) {
          final code = a.courseCode.compareTo(b.courseCode);
          return code != 0 ? code : a.courseName.compareTo(b.courseName);
        });
      out.add(
        GradeTerm(
          academicYear: rows.first.academicYear,
          semester: rows.first.semester,
          records: rows,
        ),
      );
    }
    out.sort((a, b) => b.sortKey.compareTo(a.sortKey));
    return out;
  }

  int get termCount => terms.length;

  List<GradeRecord> get _bestRecords {
    final best = <String, GradeRecord>{};
    for (final record in records) {
      final id = record.courseCode.isEmpty
          ? '${record.termKey}|${record.courseName}'
          : record.courseCode;
      final current = best[id];
      if (current == null || _isBetter(record, current)) {
        best[id] = record;
      }
    }
    return best.values.toList();
  }

  static bool _isBetter(GradeRecord candidate, GradeRecord current) {
    if (candidate.passed != current.passed) return candidate.passed;
    final scoreA = candidate.score ?? -1;
    final scoreB = current.score ?? -1;
    if (scoreA != scoreB) return scoreA > scoreB;
    return (candidate.gradePoint ?? 0) >= (current.gradePoint ?? 0);
  }

  double get earnedCredits => _bestRecords
      .where((r) => r.passed && r.credits > 0)
      .fold<double>(0, (sum, r) => sum + r.credits);

  double get averageScore {
    final valid = _bestRecords
        .where((r) => r.passed && r.credits > 0 && r.score != null)
        .toList();
    if (valid.isEmpty) return 0;
    final weight = valid.fold<double>(0, (sum, r) => sum + r.credits);
    if (weight <= 0) return 0;
    return valid.fold<double>(0, (sum, r) => sum + r.score! * r.credits) /
        weight;
  }

  double get averageGradePoint {
    final valid = _bestRecords
        .where((r) => r.passed && r.credits > 0 && (r.gradePoint ?? 0) > 0)
        .toList();
    if (valid.isEmpty) return 0;
    final weight = valid.fold<double>(0, (sum, r) => sum + r.credits);
    if (weight <= 0) return 0;
    return valid.fold<double>(0, (sum, r) => sum + r.gradePoint! * r.credits) /
        weight;
  }

  int get uniqueCourseCount => _bestRecords.length;

  int get passedCourseCount => _bestRecords.where((r) => r.passed).length;

  List<GradeRecord> get failedRecords =>
      _bestRecords.where((r) => !r.passed).toList(growable: false);

  int get failedCourseCount => failedRecords.length;

  int get failedDegreeCourseCount =>
      failedRecords.where((r) => r.degreeCourse).length;

  /// 参与绩点计算的已通过学分；部分课程只有等级成绩或没有绩点，不能计入分母。
  double get gpaCredits => _bestRecords
      .where((r) => r.passed && r.credits > 0 && (r.gradePoint ?? 0) > 0)
      .fold<double>(0, (sum, r) => sum + r.credits);

  /// 参与均分计算的已通过学分。
  double get scoredCredits => _bestRecords
      .where((r) => r.passed && r.credits > 0 && r.score != null)
      .fold<double>(0, (sum, r) => sum + r.credits);
}

enum GradeProjectionState { achieved, possible, impossible, unavailable }

/// 目标绩点/均分反推结果：剩余学分需要达到的平均水平。
class GradeProjection {
  const GradeProjection({
    required this.currentValue,
    required this.currentCredits,
    required this.targetValue,
    required this.remainingCredits,
    required this.requiredValue,
    required this.maxValue,
  });

  final double currentValue;
  final double currentCredits;
  final double targetValue;
  final double remainingCredits;
  final double requiredValue;
  final double maxValue;

  GradeProjectionState get state {
    if (remainingCredits <= 0) {
      if (currentCredits <= 0) return GradeProjectionState.unavailable;
      return currentValue + 0.000001 >= targetValue
          ? GradeProjectionState.achieved
          : GradeProjectionState.impossible;
    }
    if (requiredValue <= 0) return GradeProjectionState.achieved;
    if (requiredValue > maxValue + 0.000001) {
      return GradeProjectionState.impossible;
    }
    return GradeProjectionState.possible;
  }

  static GradeProjection gpa(
    GradeData data, {
    required double targetGpa,
    required double targetCredits,
  }) {
    return _project(
      currentValue: data.averageGradePoint,
      currentCredits: data.gpaCredits,
      earnedCredits: data.earnedCredits,
      targetValue: targetGpa,
      targetCredits: targetCredits,
      maxValue: 5.0,
    );
  }

  static GradeProjection score(
    GradeData data, {
    required double targetScore,
    required double targetCredits,
  }) {
    return _project(
      currentValue: data.averageScore,
      currentCredits: data.scoredCredits,
      earnedCredits: data.earnedCredits,
      targetValue: targetScore,
      targetCredits: targetCredits,
      maxValue: 100.0,
    );
  }

  static GradeProjection _project({
    required double currentValue,
    required double currentCredits,
    required double earnedCredits,
    required double targetValue,
    required double targetCredits,
    required double maxValue,
  }) {
    final remaining = targetCredits > earnedCredits
        ? targetCredits - earnedCredits
        : 0.0;
    final totalCredits = currentCredits + remaining;
    final required = remaining <= 0
        ? 0.0
        : (targetValue * totalCredits - currentValue * currentCredits) /
              remaining;
    return GradeProjection(
      currentValue: currentValue,
      currentCredits: currentCredits,
      targetValue: targetValue,
      remainingCredits: remaining,
      requiredValue: required,
      maxValue: maxValue,
    );
  }
}

/// 教务「学生学业情况查询」里培养方案给出的毕业学分要求。
class GraduationRequirement {
  const GraduationRequirement({
    required this.totalCredits,
    required this.earnedCredits,
    required this.fetchedAt,
  });

  /// 培养方案根节点的要求最低学分，即毕业所需总学分。
  final double totalCredits;

  /// 培养方案根节点的已获学分（教务口径，仅供对照）。
  final double earnedCredits;

  final DateTime fetchedAt;

  /// 本科培养方案一般不少于 100 学分；低于 60 多半只解析到单个课程类别。
  bool get valid => totalCredits >= 60 && totalCredits <= 400;
}
