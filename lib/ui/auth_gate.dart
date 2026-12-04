import 'package:flutter/material.dart';

import 'common.dart';
import 'map_screen.dart';
import 'sign_in_screen.dart';
import 'start_screen.dart';

/// Decides the first screen: sign-in, the name prompt for a new chef, or the
/// level map. Screens return here (via [AuthGate.restart]) after signing out.
class AuthGate extends StatefulWidget {
  final AppServices app;
  const AuthGate({super.key, required this.app});

  /// Clears the navigation stack and starts again from the gate.
  static void restart(BuildContext context, AppServices app) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => AuthGate(app: app)),
      (_) => false,
    );
  }

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Future<void>? _loading;
  String? _loadingUid;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return ListenableBuilder(
      listenable: app.auth,
      builder: (context, _) {
        if (!app.auth.signedIn) {
          _loading = null;
          _loadingUid = null;
          return SignInScreen(app: app);
        }
        if (_loadingUid != app.auth.uid) {
          _loadingUid = app.auth.uid;
          _loading = app.attachAccount();
        }
        return FutureBuilder<void>(
          future: _loading,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const _Loading();
            return app.profile.name.isEmpty ? StartScreen(app: app) : MapScreen(app: app);
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return Stage(
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: Color(0xFFFFD60A), strokeWidth: 8),
          const SizedBox(height: 24),
          Text('Loading your empire…', style: fun(32, shadows: textShadow)),
        ]),
      ),
    );
  }
}
