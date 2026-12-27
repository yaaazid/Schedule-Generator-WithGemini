import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/scope.dart';
import 'core/theme.dart';
import 'screens/shell.dart';
import 'services/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Figtree'], await rootBundle.loadString('assets/fonts/OFL-Figtree.txt'));
  });
  runApp(ScheduleApp(state: await AppState.load()));
}

class ScheduleApp extends StatelessWidget {
  const ScheduleApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: Builder(
      builder: (context) => MaterialApp(
        title: 'Schedule Generator',
        debugShowCheckedModeBanner: false,
        themeMode: context.app.mode,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const Shell(),
      ),
    ),
  );
}
