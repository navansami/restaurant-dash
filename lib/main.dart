import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';
import 'audio/sfx.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'state/profile.dart';
import 'ui/auth_gate.dart';
import 'ui/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Landscape only on mobile; on the web the Stage widget asks to rotate.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final profile = Profile();
  final app = AppServices(profile, Sfx(profile), AuthService());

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
      home: AuthGate(app: app),
    );
  }
}
