import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/update_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const YanliCampusApp(updateService: UpdateService()));
}
