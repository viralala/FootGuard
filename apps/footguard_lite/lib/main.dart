import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'screens/shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await store.load();
  runApp(const FootGuardApp());
}

/// Demo app: no login, no server. Everything runs on the phone.
class FootGuardApp extends StatelessWidget {
  const FootGuardApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'FootGuard',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: const Shell(),
        ),
      );
}
