import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_session.dart';
import 'jwxt/client.dart';
import 'jwxt/session_store.dart';
import 'models/models.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';

/// 启动时只恢复本地会话，不主动请求教务系统。
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AppSession? _session;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final cookies = await SessionStore.readCookies();
    final username = prefs.getString('jwxt_username') ?? '';

    if (cookies.isEmpty) {
      if (mounted) setState(() => _checking = false);
      return;
    }

    final xh = prefs.getString('jwxt_profile_xh') ?? username;
    final xm = prefs.getString('jwxt_profile_xm') ?? '';
    final client = JwxtClient()..importCookies(cookies);
    final session = AppSession(
      profile: Profile(xh: xh, xm: xm),
      client: client,
      username: username,
      termStartOverride: prefs.getString('jwxt_term_start') ?? '',
    );

    if (!mounted) {
      client.close();
      return;
    }
    setState(() {
      _session = session;
      _checking = false;
    });
  }

  @override
  void dispose() {
    _session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const _LaunchScreen();
    final session = _session;
    if (session != null) return HomePage(session: session);
    return const LoginPage();
  }
}

class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/app-icon.png', width: 88, height: 88),
            ),
            const SizedBox(height: 20),
            Text(
              '烟理校园',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
