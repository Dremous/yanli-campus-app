import 'package:material_ui/material_ui.dart';

import '../app_session.dart';
import '../core/app_version.dart';
import '../core/cache_store.dart';
import '../core/profile_store.dart';
import '../core/update_service.dart';
import '../core/term.dart';
import '../jwxt/errors.dart';
import '../jwxt/session_store.dart';
import '../models/demo_data.dart';
import '../models/models.dart';
import '../widgets/update_prompt.dart';
import 'calendar_view.dart';
import 'grades_view.dart';
import 'login_page.dart';
import 'personal_info_page.dart';
import 'schedule_view.dart';
import 'settings_view.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.session, this.updateService});

  final AppSession session;
  final UpdateService? updateService;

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
  bool _checkingUpdate = false;
  String _updateMessage = '';

  @override
  void initState() {
    super.initState();
    _restoreCache();
  }

  Future<void> _restoreCache() async {
    final localProfile = await ProfileStore.read();
    if (widget.session.demo) {
      if (!mounted) return;
      setState(() {
        _termStartOverride = localProfile?.termStart ?? '';
        widget.session.termStartOverride = _termStartOverride;
        _schedule = DemoData.schedule();
        _calendar = DemoData.calendar();
        _grades = DemoData.grades();
      });
      return;
    }

    final username = widget.session.username;
    final cachedSchedule = await CacheStore.readSchedule(username);
    final cachedCalendar = await CacheStore.readCalendar(username);
    final cachedGrades = await CacheStore.readGrades(username);
    if (!mounted) return;
    final cachedProfile = cachedSchedule?.profile;
    if (cachedProfile != null && cachedProfile.xh.isNotEmpty) {
      widget.session.profile = cachedProfile;
    }
    setState(() {
      _termStartOverride =
          localProfile?.termStart ?? widget.session.termStartOverride;
      widget.session.termStartOverride = _termStartOverride;
      _schedule = cachedSchedule;
      _calendar = cachedCalendar;
      _grades = cachedGrades;
    });
  }

  Future<void> _loadSchedule({String? semester}) async {
    setState(() {
      _loadingSchedule = true;
      _scheduleError = null;
    });
    try {
      await widget.session.ensureLoggedIn();
      final data = await widget.session.loadSchedule(semester: semester);
      await CacheStore.saveSchedule(widget.session.username, data);
      final profile = data.profile;
      if (profile != null && profile.xh.isNotEmpty) {
        widget.session.profile = profile;
        await ProfileStore.saveIdentity(
          username: widget.session.username,
          profile: profile,
        );
      }
      if (!mounted) return;
      setState(() {
        _schedule = data;
        _loadingSchedule = false;
      });
    } on JwxtException catch (e) {
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      if (!mounted) return;
      setState(() {
        _scheduleError = e.message;
        _loadingSchedule = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scheduleError = '课表加载失败：$e';
        _loadingSchedule = false;
      });
    }
  }

  Future<void> _loadCalendar() async {
    if (_loadingCalendar) return;
    setState(() {
      _loadingCalendar = true;
      _calendarError = null;
    });
    try {
      await widget.session.ensureLoggedIn();
      final data = await widget.session.loadCalendar();
      await CacheStore.saveCalendar(widget.session.username, data);
      if (!mounted) return;
      setState(() {
        _calendar = data;
        _loadingCalendar = false;
      });
    } on JwxtException catch (e) {
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      if (!mounted) return;
      setState(() {
        _calendarError = e.message;
        _loadingCalendar = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _calendarError = '校历加载失败：$e';
        _loadingCalendar = false;
      });
    }
  }

  Future<void> _loadGrades() async {
    if (_loadingGrades) return;
    setState(() {
      _loadingGrades = true;
      _gradeError = null;
    });
    try {
      await widget.session.ensureLoggedIn();
      final data = await widget.session.loadGrades();
      await CacheStore.saveGrades(widget.session.username, data);
      if (!mounted) return;
      setState(() {
        _grades = data;
        _loadingGrades = false;
      });
    } on JwxtException catch (e) {
      if (e.code == 'SESSION_EXPIRED') {
        await _handleSessionExpired();
        return;
      }
      if (!mounted) return;
      setState(() {
        _gradeError = e.message;
        _loadingGrades = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gradeError = '成绩加载失败：$e';
        _loadingGrades = false;
      });
    }
  }

  void _selectTab(int index) {
    setState(() => _tab = index);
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
    await ProfileStore.saveTermStart(text);
    if (!mounted) return;
    setState(() => _termStartOverride = text);
    widget.session.termStartOverride = text;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('开学第一周已设为 $text')));
  }

  Future<void> _handleSessionExpired() async {
    await SessionStore.clearCookies();
    widget.session.close();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const LoginPage(notice: '登录状态已失效，请重新登录'),
      ),
    );
  }

  Future<void> _clearTermStart() async {
    await ProfileStore.clear();
    await SessionStore.clearCookies();
    await CacheStore.clearUser(widget.session.username);
    if (!mounted) return;
    setState(() => _termStartOverride = '');
    widget.session.termStartOverride = '';
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('本地数据已清除')));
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
    if (confirmed != true) return;
    await SessionStore.clearCookies();
    await CacheStore.clearUser(widget.session.username);
    widget.session.close();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  String get _effectiveTermStart => _termStartOverride.isNotEmpty
      ? _termStartOverride
      : (_schedule?.termStartDate ?? '');

  int get _currentWeek {
    final start = parseDate(_effectiveTermStart);
    if (start != null) return weekOfTerm(start);
    return _schedule?.currentWeek ?? 0;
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
          currentWeek: _currentWeek,
          onRefresh: _loadCalendar,
        ),
        GradesView(
          data: _grades,
          loading: _loadingGrades,
          error: _gradeError,
          onRefresh: _loadGrades,
        ),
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
          onClear: _clearTermStart,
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
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: '我的',
      ),
    ];

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: 190,
              child: NavigationRail(
                selectedIndex: _tab,
                onDestinationSelected: _selectTab,
                labelType: NavigationRailLabelType.all,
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
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: Text('我的'),
                  ),
                ],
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
