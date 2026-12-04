import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';
import 'audio/sfx.dart';
import 'state/profile.dart';
import 'ui/common.dart';
import 'ui/map_screen.dart';
import 'ui/start_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Landscape only on mobile; on the web the Stage widget asks to rotate.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);

  final profile = Profile();
  final repo = LocalSaveRepository();
  final saved = await repo.load();
  if (saved != null) profile.loadJson(saved);
  final app = AppServices(profile, repo, Sfx(profile));

  runApp(DoughApp(app: app));
}

class DoughApp extends StatelessWidget {
  final AppServices app;
  const DoughApp({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kGameTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFFF5400), useMaterial3: true),
      home: app.profile.name.isEmpty ? StartScreen(app: app) : MapScreen(app: app),
    );
  }
}
