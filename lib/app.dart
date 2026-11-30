import 'package:material_ui/material_ui.dart';

import 'auth_gate.dart';
import 'core/app_theme.dart';
import 'core/update_service.dart';

class YanliCampusApp extends StatelessWidget {
  const YanliCampusApp({super.key, this.updateService});

  final UpdateService? updateService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '烟理校园',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: AuthGate(updateService: updateService),
    );
  }
}
