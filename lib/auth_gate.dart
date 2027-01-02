import 'package:material_ui/material_ui.dart';

import 'app_session.dart';
import 'core/app_version.dart';
import 'core/cache_store.dart';
import 'core/profile_store.dart';
import 'core/secure_storage.dart';
import 'core/update_service.dart';
import 'electricity/electricity_store.dart';
import 'jwxt/client.dart';
import 'jwxt/session_store.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'widgets/update_prompt.dart';

/// 启动时只恢复本地会话，不主动请求教务系统。
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.updateService});

  final UpdateService? updateService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AppSession? _session;
  bool _checking = true;
  String? _restoreError;
  bool _updateCheckStarted = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    JwxtClient? pendingClient;
    try {
      if (await SessionStore.wasLoggedOut()) {
        // 用户已退出或关闭自动登录：即使上次删除 Cookie 失败，
        // 也不能用残留 Cookie 与保留的身份信息自动登录旧账号。
        await SessionStore.clearCookies();
        await _clearElectricityBinding();
        if (mounted) {
          setState(() {
            _checking = false;
            _restoreError = null;
          });
          _scheduleUpdateCheck();
        }
        return;
      }
      await CacheStore.migrateLegacyAll();
      final cookies = await SessionStore.readCookies();
      final localProfile = await ProfileStore.read();

      if (cookies.isEmpty || localProfile == null) {
        if (cookies.isNotEmpty) await SessionStore.clearCookies();
        await _clearElectricityBinding();
        if (mounted) {
          setState(() {
            _checking = false;
            _restoreError = null;
          });
          _scheduleUpdateCheck();
        }
        return;
      }

      final client = JwxtClient()
        ..importCookies(cookies)
        ..onCookiesChanged = SessionStore.saveCookiesLater;
      pendingClient = client;
      final session = AppSession(
        profile: localProfile.profile,
        client: client,
        username: localProfile.username,
        termStartOverride: localProfile.termStart,
      );

      if (!mounted) {
        client.close();
        return;
      }
      setState(() {
        _session = session;
        _checking = false;
        _restoreError = null;
      });
      pendingClient = null;
      _scheduleUpdateCheck();
    } on SecureStorageReadException catch (error) {
      // 读取失败不等于没有会话：保留 Cookie、身份和电费绑定，允许用户重试。
      pendingClient?.onCookiesChanged = null;
      pendingClient?.close();
      debugPrint('读取本地登录信息失败：$error');
      if (!mounted) return;
      setState(() {
        _session = null;
        _checking = false;
        _restoreError = '读取本地登录信息失败，请检查系统安全存储后重试';
      });
    } catch (error) {
      pendingClient?.onCookiesChanged = null;
      pendingClient?.close();
      debugPrint('恢复本地会话失败：$error');
      if (!mounted) return;
      setState(() {
        _session = null;
        _checking = false;
        _restoreError = '恢复本地登录信息失败，请重试';
      });
    }
  }

  void _retryRestore() {
    if (_checking) return;
    setState(() {
      _checking = true;
      _restoreError = null;
    });
    _restore();
  }

  Future<void> _clearElectricityBinding() async {
    try {
      await ElectricityStore.clear();
    } catch (error) {
      debugPrint('清除电费绑定失败：$error');
    }
  }

  void _scheduleUpdateCheck() {
    final service = widget.updateService;
    if (service == null || _updateCheckStarted) return;
    _updateCheckStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final check = await service.check(currentVersion: appVersion);
        if (!mounted || !check.hasUpdate) return;
        await showUpdateAvailableDialog(
          context: context,
          check: check,
          service: service,
        );
      } catch (_) {
        // 自动检查失败不打扰用户，设置页仍可手动重试。
      }
    });
  }

  @override
  void dispose() {
    _session?.client?.onCookiesChanged = null;
    _session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const _LaunchScreen();
    final restoreError = _restoreError;
    if (restoreError != null) {
      return _LaunchScreen(error: restoreError, onRetry: _retryRestore);
    }
    final session = _session;
    if (session != null) {
      return HomePage(session: session, updateService: widget.updateService);
    }
    return LoginPage(updateService: widget.updateService);
  }
}

class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen({this.error, this.onRetry});

  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final error = this.error;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset(
                  'assets/app-icon.png',
                  width: 88,
                  height: 88,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '烟理校园',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              if (error == null)
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: scheme.primary,
                  ),
                )
              else ...[
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: scheme.onSurface.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: onRetry, child: const Text('重试')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
