import 'package:material_ui/material_ui.dart';

import '../app_session.dart';
import '../core/app_version.dart';
import '../core/cache_store.dart';
import '../core/profile_store.dart';
import '../core/study_plan_store.dart';
import '../core/update_service.dart';
import '../core/term.dart';
import '../electricity/electricity_store.dart';
import '../jwxt/errors.dart';
import '../jwxt/session_store.dart';
import '../models/demo_data.dart';
import '../models/models.dart';
import '../widgets/update_prompt.dart';
import 'calendar_view.dart';
import 'electricity_page.dart';
import 'grades_view.dart';
import 'login_page.dart';
import 'personal_info_page.dart';
import 'schedule_view.dart';
import 'settings_view.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.session,
    this.updateService,
    this.initialNotice,
  });

  final AppSession session;
  final UpdateService? updateService;
  final String? initialNotice;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  ScheduleData? _schedule;
  CalendarData? _calendar;
  GradeData? _grades;
  bool _loadingSchedule = false;
  bool _loadingCalendar = false;
  bool _loadingGrades = false;
  String? _scheduleError;
  String? _calendarError;
  String? _gradeError;
  String _termStartOverride = '';
  String _scheduleTermStartDate = '';
  String? _calendarSemester;
  bool _checkingUpdate = false;
  bool _electricityStarted = false;
  String _updateMessage = '';
  int _dataEpoch = 0;
  bool _endingSession = false;

  @override
  void initState() {
    super.initState();
    _restoreCache();
    final notice = widget.initialNotice;
    if (notice != null && notice.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(notice)));
      });
    }
  }

  Future<void> _restoreCache() async {
    if (!widget.session.demo && !widget.session.remember) return;
    final epoch = _dataEpoch;
    try {
      final localProfile = widget.session.demo
          ? null
          : await _readCacheSafe('本机身份', ProfileStore.read);
      if (!mounted || epoch != _dataEpoch) return;
      if (widget.session.demo) {
        setState(() {
          _termStartOverride = '';
          widget.session.termStartOverride = '';
          _schedule = DemoData.schedule();
          _scheduleTermStartDate = _schedule?.termStartDate ?? '';
          _calendar = DemoData.calendar();
          _calendarSemester =
              _semesterValueFromCalendar(_calendar) ??
              _schedule?.currentSemester?.value;
          _grades = DemoData.grades();
        });
        return;
      }

      final username = widget.session.username;
      final cachedSchedule = await _readCacheSafe(
        '课表',
        () => CacheStore.readSchedule(username),
      );
      final cachedCalendar = await _readCacheSafe(
        '校历',
        () => CacheStore.readCalendar(username),
      );
      final cachedGrades = await _readCacheSafe(
        '成绩',
        () => CacheStore.readGrades(username),
      );
      if (!mounted || epoch != _dataEpoch) return;
      final applySchedule = _schedule == null && !_loadingSchedule;
      final applyCalendar = _calendar == null && !_loadingCalendar;
      final applyGrades = _grades == null && !_loadingGrades;
      if (applySchedule) {
        final cachedProfile = cachedSchedule?.profile;
        if (cachedProfile != null && cachedProfile.xh.isNotEmpty) {
          widget.session.profile = cachedProfile;
        }
      }
      setState(() {
        if (_termStartOverride.isEmpty) {
          _termStartOverride =
              localProfile?.termStart ?? widget.session.termStartOverride;
          widget.session.termStartOverride = _termStartOverride;
        }
        if (applySchedule) {
          _schedule = cachedSchedule;
          _scheduleTermStartDate =
              cachedSchedule != null &&
                  (cachedSchedule.currentSemester?.isCurrentAt(DateTime.now()) ??
                      false)
              ? cachedSchedule.termStartDate
              : '';
        }
        if (applyCalendar) {
          _calendar = cachedCalendar;
        }
        if (applyGrades) {
          _grades = cachedGrades;
        }
        _calendarSemester ??=
            _semesterValueFromCalendar(_calendar) ??
            _schedule?.currentSemester?.value;
      });
    } catch (error) {
      debugPrint('恢复本地缓存失败：$error');
    }
  }

  Future<T?> _readCacheSafe<T>(
    String label,
    Future<T?> Function() read,
  ) async {
    try {
      return await read();
    } catch (error) {
      debugPrint('恢复$label失败：$error');
      return null;
    }
  }

  Future<void> _loadSchedule({String? semester}) async {
    if (_loadingSchedule || !mounted) return;
    final epoch = _dataEpoch;
    setState(() {
      _loadingSchedule = true;
      _scheduleError = null;
    });
    try {
      await widget.session.ensureLoggedIn();
      if (!mounted || epoch != _dataEpoch) return;
      final data = await widget.session.loadSchedule(semester: semester);
      if (!mounted || epoch != _dataEpoch) return;
      final isDemo = widget.session.demo || data.demo;
      if (!isDemo) {
        final profile = data.profile;
        if (profile != null && profile.xh.isNotEmpty) {
          widget.session.profile = profile;
        }
        if (widget.session.remember) {
          await CacheStore.saveSchedule(widget.session.username, data);
          if (!mounted || epoch != _dataEpoch) return;
          if (profile != null && profile.xh.isNotEmpty) {
            await ProfileStore.saveIdentity(
              username: widget.session.username,
              profile: profile,
            );
          }
        }
      }
      if (!mounted || epoch != _dataEpoch) return;
      final visible = _visibleCalendarSemesters(data);
      final selected = _calendarSemester;
      final nextCalendarSemester =
          selected != null && visible.any((s) => s.value == selected)
          ? selected
          : data.currentSemester?.value;
      setState(() {
        _schedule = data;
        if (data.currentSemester?.isCurrentAt(DateTime.now()) ?? false) {
          _scheduleTermStartDate = data.termStartDate;
        }
        _calendarSemester = nextCalendarSemester;
        _loadingSchedule = false;
      });
    } on JwxtException catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _scheduleError = e.message;
        _loadingSchedule = false;
      });
    } catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      setState(() {
        _scheduleError = '课表加载失败：$e';
        _loadingSchedule = false;
      });
    }
  }

  Future<void> _loadCalendar({String? semester}) async {
    if (_loadingCalendar || !mounted) return;
    final epoch = _dataEpoch;
    final previousSemester = _calendarSemester;
    final target =
        semester ?? _calendarSemester ?? _schedule?.currentSemester?.value;
    setState(() {
      _loadingCalendar = true;
      _calendarError = null;
      _calendarSemester = target;
    });
    try {
      await widget.session.ensureLoggedIn();
      if (!mounted || epoch != _dataEpoch) return;
      final visible = _visibleCalendarSemesters();
      final selected = target == null
          ? const <Semester>[]
          : visible.where((s) => s.value == target).toList();
      final isCurrent =
          target == null ||
          (selected.isNotEmpty
              ? selected.first.isCurrentAt(DateTime.now())
              : target == currentAcademicSemester(DateTime.now()).value);
      final data = await widget.session.loadCalendar(
        semesterLabel: selected.isEmpty ? null : selected.first.label,
        termStart: isCurrent ? _effectiveTermStart : '',
      );
      if (!mounted || epoch != _dataEpoch) return;
      if (!widget.session.demo && widget.session.remember) {
        await CacheStore.saveCalendar(widget.session.username, data);
      }
      if (!mounted || epoch != _dataEpoch) return;
      setState(() {
        _calendar = data;
        _calendarSemester = _semesterValueFromCalendar(data) ?? target;
        _loadingCalendar = false;
      });
    } on JwxtException catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      setState(() {
        if (_calendarSemester == target) {
          _calendarSemester = previousSemester;
        }
        _calendarError = e.message;
        _loadingCalendar = false;
      });
    } catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      setState(() {
        if (_calendarSemester == target) {
          _calendarSemester = previousSemester;
        }
        _calendarError = '校历加载失败：$e';
        _loadingCalendar = false;
      });
    }
  }

  Future<void> _loadGrades() async {
    if (_loadingGrades) return;
    final epoch = _dataEpoch;
    setState(() {
      _loadingGrades = true;
      _gradeError = null;
    });
    try {
      await widget.session.ensureLoggedIn();
      if (!mounted || epoch != _dataEpoch) return;
      final data = await widget.session.loadGrades();
      if (!mounted || epoch != _dataEpoch) return;
      if (!widget.session.demo && widget.session.remember) {
        await CacheStore.saveGrades(widget.session.username, data);
      }
      if (!mounted || epoch != _dataEpoch) return;
      setState(() {
        _grades = data;
        _loadingGrades = false;
      });
    } on JwxtException catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      setState(() {
        _gradeError = e.message;
        _loadingGrades = false;
      });
    } catch (e) {
      if (!mounted || epoch != _dataEpoch) return;
      setState(() {
        _gradeError = '成绩加载失败：$e';
        _loadingGrades = false;
      });
    }
  }

  /// 学业规划里的毕业总学分：直接读教务「学生学业情况」的培养方案。
  Future<GraduationRequirement?> _loadGraduationRequirement() async {
    if (widget.session.demo) return null;
    final epoch = _dataEpoch;
    try {
      await widget.session.ensureLoggedIn();
      if (!mounted || epoch != _dataEpoch) return null;
      final data = await widget.session.loadGraduationRequirement();
      if (!mounted || epoch != _dataEpoch) return null;
      return data;
    } on JwxtException catch (e) {
      if (!mounted || epoch != _dataEpoch) return null;
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return null;
      }
      rethrow;
    } catch (_) {
      if (!mounted || epoch != _dataEpoch) return null;
      rethrow;
    }
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      if (index == 3) _electricityStarted = true;
    });
    if (index == 2 &&
        !widget.session.demo &&
        _grades == null &&
        !_loadingGrades) {
      _loadGrades();
    }
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PersonalInfoPage(
          profile: _schedule?.profile ?? widget.session.profile,
          username: widget.session.username,
          demo: widget.session.demo,
          termStart: _effectiveTermStart,
          currentWeek: _currentWeek,
          schedule: _schedule,
          calendar: _calendar,
          grades: _grades,
        ),
      ),
    );
  }

  Future<void> _saveTermStart(DateTime date) async {
    final text = formatDate(date);
    var saved = true;
    if (!widget.session.demo && widget.session.remember) {
      saved = await ProfileStore.saveTermStart(text);
    }
    if (!mounted) return;
    setState(() => _termStartOverride = text);
    widget.session.termStartOverride = text;
    final message = saved ? '开学第一周已设为 $text' : '已设为 $text，但未能保存到本机';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _disposeCurrentSession() async {
    _endingSession = true;
    _dataEpoch++;
    final client = widget.session.client;
    client?.onCookiesChanged = null;
    widget.session.close();
    if (widget.session.demo) return true;
    await SessionStore.markLoggedOut();
    return SessionStore.clearCookies();
  }

  Future<bool> _clearElectricityBinding() async {
    try {
      await ElectricityStore.clear();
      return true;
    } catch (error) {
      debugPrint('清除电费绑定失败：$error');
      return false;
    }
  }

  Future<bool> _runCleanup(
    Future<bool> Function() task,
    String label,
  ) async {
    try {
      return await task();
    } catch (error) {
      debugPrint('$label失败：$error');
      return false;
    }
  }

  void _resetLocalState() {
    if (!mounted) return;
    setState(() {
      _schedule = null;
      _calendar = null;
      _grades = null;
      _scheduleError = null;
      _calendarError = null;
      _gradeError = null;
      _termStartOverride = '';
      _scheduleTermStartDate = '';
      _calendarSemester = null;
      _loadingSchedule = false;
      _loadingCalendar = false;
      _loadingGrades = false;
      _tab = 0;
      _electricityStarted = false;
    });
    widget.session.termStartOverride = '';
  }

  Future<void> _handleSessionExpired() async {
    if (_endingSession || !mounted) return;
    await _disposeCurrentSession();
    await _clearElectricityBinding();
    if (!mounted) return;
    _resetLocalState();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginPage(
          notice: '登录状态已失效，请重新登录',
          updateService: widget.updateService,
        ),
      ),
    );
  }

  Future<void> _clearLocalData() async {
    // 演示模式只使用内存数据，不能清除真实账号在本机保存的身份与缓存。
    if (widget.session.demo || _endingSession) return;
    final sessionCleared = await _disposeCurrentSession();
    final electricityCleared = await _clearElectricityBinding();
    final profileCleared = await _runCleanup(ProfileStore.clear, '清除本机身份');
    final cacheCleared = await _runCleanup(() async {
      await CacheStore.clearAll();
      return true;
    }, '清除本地缓存');
    final planCleared = await _runCleanup(
      StudyPlanStore.clearAll,
      '清除学业规划设置',
    );
    final cleaned =
        sessionCleared &&
        electricityCleared &&
        profileCleared &&
        cacheCleared &&
        planCleared;
    if (!mounted) return;
    _resetLocalState();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginPage(
          notice: cleaned ? '本地数据已清除，请重新登录' : '已退出登录，但部分本地数据清除失败，请重试',
          updateService: widget.updateService,
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('将关闭当前会话、清除自动登录与本地缓存，并返回登录页。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _endingSession) return;
    final demo = widget.session.demo;
    final username = widget.session.username;
    await _disposeCurrentSession();
    if (!demo) {
      await _clearElectricityBinding();
      if (username.isNotEmpty) {
        await _runCleanup(() async {
          await CacheStore.clearUser(username);
          return true;
        }, '清除本机缓存');
      }
    }
    if (!mounted) return;
    _resetLocalState();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginPage(updateService: widget.updateService),
      ),
    );
  }

  String get _effectiveTermStart {
    if (_termStartOverride.isNotEmpty) return _termStartOverride;
    if (_scheduleTermStartDate.isNotEmpty) return _scheduleTermStartDate;
    final schedule = _schedule;
    if (schedule != null &&
        (schedule.currentSemester?.isCurrentAt(DateTime.now()) ?? false)) {
      return schedule.termStartDate;
    }
    return '';
  }

  int get _currentWeek {
    final start = parseDate(_effectiveTermStart);
    if (start != null) return weekOfTerm(start);
    final schedule = _schedule;
    if (schedule != null &&
        (schedule.currentSemester?.isCurrentAt(DateTime.now()) ?? false)) {
      return schedule.currentWeek;
    }
    return 0;
  }

  List<Semester> _visibleCalendarSemesters([ScheduleData? source]) {
    final data = source ?? _schedule;
    if (data == null) return const [];
    final current = currentAcademicSemester(DateTime.now());
    return data.semesters
        .where((s) => !s.isThirdTerm && !s.isAfter(current))
        .toList(growable: false);
  }

  int get _calendarCurrentWeek {
    if (_calendarSemester == null) return 0;
    final current = currentAcademicSemester(DateTime.now()).value;
    return _calendarSemester == current ? _currentWeek : 0;
  }

  String? _semesterValueFromCalendar(CalendarData? data) {
    final title = data?.title ?? '';
    final match = RegExp(
      r'(\d{4})-(\d{4})\s*学年\s*第?\s*([一二三123])\s*学期',
    ).firstMatch(title);
    if (match == null) return null;
    final year = int.tryParse(match.group(1) ?? '');
    final rawTerm = match.group(3) ?? '';
    final term = int.tryParse(rawTerm) ?? switch (rawTerm) {
      '一' => 1,
      '二' => 2,
      '三' => 3,
      _ => null,
    };
    if (year == null || term == null || term == 3) return null;
    return '$year|${term == 1 ? '3' : '12'}';
  }

  Future<void> _checkForUpdates() async {
    final service = widget.updateService;
    if (service == null || _checkingUpdate) return;
    setState(() {
      _checkingUpdate = true;
      _updateMessage = '';
    });
    try {
      final check = await service.check(currentVersion: appVersion);
      if (!mounted) return;
      if (check.hasUpdate) {
        setState(() => _updateMessage = '发现新版本 ${check.latestVersion}');
        await showUpdateAvailableDialog(
          context: context,
          check: check,
          service: service,
        );
      } else {
        setState(() => _updateMessage = '已是最新版本');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已是最新版本')),
        );
      }
    } on UpdateException catch (error) {
      if (!mounted) return;
      setState(() => _updateMessage = '检查更新失败');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _updateMessage = '检查更新失败');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('检查更新失败，请稍后再试')));
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Widget _buildBody() {
    return IndexedStack(
      index: _tab,
      children: [
        ScheduleView(
          data: _schedule,
          loading: _loadingSchedule,
          error: _scheduleError,
          termStartOverride: _termStartOverride,
          calendar: _calendar,
          onLoad: _loadSchedule,
          onRetry: () => _loadSchedule(),
        ),
        CalendarView(
          data: _calendar,
          loading: _loadingCalendar,
          error: _calendarError,
          termStart: _effectiveTermStart,
          currentWeek: _calendarCurrentWeek,
          onRefresh: () => _loadCalendar(),
          semesters: _visibleCalendarSemesters(),
          semester: _calendarSemester,
          onSemesterChanged: (value) => _loadCalendar(semester: value),
        ),
        GradesView(
          data: _grades,
          loading: _loadingGrades,
          error: _gradeError,
          onRefresh: _loadGrades,
          loadRequirement: _loadGraduationRequirement,
          username: widget.session.username,
          persistPlan: widget.session.remember && !widget.session.demo,
        ),
        if (_electricityStarted)
          ElectricityPage(demo: widget.session.demo, embedded: true)
        else
          const SizedBox.shrink(),
        SettingsView(
          profile: widget.session.profile,
          username: widget.session.username,
          demo: widget.session.demo,
          termStart: _effectiveTermStart,
          onOpenProfile: _openProfile,
          onCheckUpdate: _checkForUpdates,
          checkingUpdate: _checkingUpdate,
          updateMessage: _updateMessage,
          onTermStartChanged: _saveTermStart,
          onClear: _clearLocalData,
          onLogout: _logout,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.grid_view_outlined),
        selectedIcon: Icon(Icons.grid_view),
        label: '课表',
      ),
      const NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month),
        label: '校历',
      ),
      const NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined),
        selectedIcon: Icon(Icons.bar_chart),
        label: '成绩',
      ),
      const NavigationDestination(
        icon: Icon(Icons.bolt_outlined),
        selectedIcon: Icon(Icons.bolt),
        label: '电费',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: '我的',
      ),
    ];

    if (wide) {
      final scheme = Theme.of(context).colorScheme;
      return Scaffold(
        body: Row(
          children: [
            ColoredBox(
              color: scheme.surface,
              child: SafeArea(
                right: false,
                child: SizedBox(
                  width: 190,
                  child: Column(
                    children: [
                      Expanded(
                        child: NavigationRail(
                          selectedIndex: _tab,
                          onDestinationSelected: _selectTab,
                          labelType: NavigationRailLabelType.all,
                          groupAlignment: -1,
                          leading: Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 8),
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.asset(
                                    'assets/app-icon.png',
                                    width: 48,
                                    height: 48,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  '烟理校园',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          destinations: const [
                            NavigationRailDestination(
                              icon: Icon(Icons.grid_view_outlined),
                              selectedIcon: Icon(Icons.grid_view),
                              label: Text('课表'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.calendar_month_outlined),
                              selectedIcon: Icon(Icons.calendar_month),
                              label: Text('校历'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.bar_chart_outlined),
                              selectedIcon: Icon(Icons.bar_chart),
                              label: Text('成绩'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.bolt_outlined),
                              selectedIcon: Icon(Icons.bolt),
                              label: Text('电费'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.person_outline),
                              selectedIcon: Icon(Icons.person),
                              label: Text('我的'),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'v$appVersion',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _buildBody()),
          ],
        ),
      );
    }

    return Scaffold(
      body: _buildBody(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
        destinations: destinations,
      ),
    );
  }
}
