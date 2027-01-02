import 'package:material_ui/material_ui.dart';

import '../app_session.dart';
import '../core/cache_store.dart';
import '../core/profile_store.dart';
import '../core/study_plan_store.dart';
import '../core/update_service.dart';
import '../electricity/electricity_store.dart';
import '../jwxt/client.dart';
import '../jwxt/errors.dart';
import '../jwxt/session_store.dart';
import '../models/demo_data.dart';
import 'home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.notice = '',
    this.updateService,
    this.clientFactory,
  });

  final String notice;
  final UpdateService? updateService;
  final JwxtClient Function()? clientFactory;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _remember = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _error = widget.notice;
    _prefillSavedUsername();
  }

  Future<void> _prefillSavedUsername() async {
    try {
      final profile = await ProfileStore.read();
      if (!mounted) return;
      final saved = profile?.username ?? '';
      if (saved.isNotEmpty && _username.text.isEmpty) {
        _username.text = saved;
      }
    } catch (error) {
      debugPrint('读取已保存学号失败：$error');
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;
    final username = _username.text.trim();
    final password = _password.text;
    if (username.isEmpty) {
      setState(() => _error = '请输入学号');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = '请输入密码');
      return;
    }

    setState(() {
      _loading = true;
      _error = '';
    });

    final factory = widget.clientFactory;
    final client = factory == null ? JwxtClient() : factory();
    var cleanupFailed = false;
    try {
      final profile = await client.login(username, password);
      if (_remember) {
        final identitySaved = await ProfileStore.saveIdentity(
          username: username,
          profile: profile,
        );
        final cookiesSaved = await SessionStore.saveCookies(
          client.exportCookies(),
        );
        if (identitySaved && cookiesSaved) {
          await SessionStore.markLoggedIn();
        }
        client.onCookiesChanged = SessionStore.saveCookiesLater;
      } else {
        await SessionStore.markLoggedOut();
        final cleaned = <bool>[
          await SessionStore.clearCookies(),
          await _runCleanup(ProfileStore.clear, '清除本机身份'),
          await _runCleanup(() async {
            await CacheStore.clearAll();
            return true;
          }, '清除本地缓存'),
          await _runCleanup(StudyPlanStore.clearAll, '清除学业规划设置'),
          await _runCleanup(() async {
            await ElectricityStore.clear();
            return true;
          }, '清除电费绑定'),
        ];
        cleanupFailed = cleaned.any((ok) => !ok);
      }
      if (!mounted) {
        client.close();
        return;
      }
      final session = AppSession(
        profile: profile,
        client: client,
        username: username,
        remember: _remember,
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomePage(
            session: session,
            updateService: widget.updateService,
            initialNotice: cleanupFailed
                ? '部分本地数据清理失败，请到“我的-清除本地数据”重试'
                : null,
          ),
        ),
      );
    } on JwxtException catch (e) {
      client.close();
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      client.close();
      if (!mounted) return;
      setState(() => _error = '登录失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _runCleanup(Future<bool> Function() task, String label) async {
    try {
      return await task();
    } catch (error) {
      debugPrint('$label失败：$error');
      return false;
    }
  }

  void _enterDemo() {
    final session = AppSession(profile: DemoData.profile, demo: true);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomePage(
          session: session,
          updateService: widget.updateService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primary.withValues(alpha: 0.12),
              Theme.of(context).scaffoldBackgroundColor,
              scheme.secondary.withValues(alpha: 0.06),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Image.asset(
                          'assets/app-icon.png',
                          width: 104,
                          height: 104,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '烟理校园',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 27,
                        height: 1.26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '烟台理工学院 · 校园信息助手',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurface.withValues(alpha: 0.58),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '登录教务系统',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '密码只在本机加密后提交，不保存密码。开启自动登录后仅加密保存教务会话、学号姓名与本地缓存。',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.56),
                              ),
                            ),
                            const SizedBox(height: 18),
                            TextField(
                              controller: _username,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: '学号',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _password,
                              obscureText: _obscure,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _login(),
                              decoration: InputDecoration(
                                labelText: '密码',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscure ? '显示密码' : '隐藏密码',
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                            ),
                            if (_error.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.errorContainer.withValues(
                                    alpha: 0.7,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      size: 18,
                                      color: scheme.error,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error,
                                        style: TextStyle(
                                          color: scheme.error,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            CheckboxListTile(
                              value: _remember,
                              onChanged: _loading
                                  ? null
                                  : (value) => setState(
                                      () => _remember = value ?? true,
                                    ),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              title: const Text('自动登录'),
                              subtitle: const Text('会话、学号姓名与缓存均加密保存在本机'),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              onPressed: _loading ? null : _login,
                              child: _loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                      ),
                                    )
                                  : const Text('登录'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _loading ? null : _enterDemo,
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('没有账号？先看看演示'),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      '非官方校园工具，仅用于查询本人课表、校历与成绩。\n登录即表示同意仅将数据用于本机展示。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: scheme.onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
