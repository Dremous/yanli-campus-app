import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'pages/login_page.dart';

class YanliCampusApp extends StatelessWidget {
  const YanliCampusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '烟理校园',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const LoginPage(),
    );
  }
}
