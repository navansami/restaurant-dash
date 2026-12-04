import 'package:flutter/material.dart';

import '../app_config.dart';
import '../services/auth_service.dart';
import 'common.dart';
import 'start_screen.dart' show FoodRain;

/// Sign in with Google or email, or jump straight in as a guest.
class SignInScreen extends StatefulWidget {
  final AppServices app;
  const SignInScreen({super.key, required this.app});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 3))
    ..repeat();
  bool _emailMode = false;
  bool _busy = false;
  String? _error;

  AuthService get auth => widget.app.auth;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stage(
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.3),
            radius: 1.2,
            colors: [Color(0xFFFF9E00), Color(0xFFFF5400), Color(0xFF9D0208)],
          ),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (_, _) => CustomPaint(painter: FoodRain(_anim.value)),
            ),
          ),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const TitleText(kGameTitle, size: 110),
              const SizedBox(height: 4),
              Text(kGameSubtitle, style: fun(32, shadows: textShadow)),
              const SizedBox(height: 40),
              Container(
                width: 720,
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFFFF),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 12))],
                ),
                child: _emailMode ? _emailPanel() : _choicePanel(),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _choicePanel() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Sign in to save your empire', style: fun(34, color: const Color(0xFF3A0CA3))),
      const SizedBox(height: 6),
      Text('Your progress follows you to any device, and you can join the leaderboards.',
          textAlign: TextAlign.center, style: fun(20, color: const Color(0xFF555577), weight: FontWeight.w500)),
      const SizedBox(height: 22),
      ChunkyButton(
        label: 'Continue with Google',
        icon: Icons.g_mobiledata_rounded,
        color: const Color(0xFF4361EE),
        onTap: _busy ? null : () => _run(auth.signInWithGoogle),
      ),
      const SizedBox(height: 10),
      ChunkyButton(
        label: 'Use email',
        icon: Icons.email_rounded,
        color: const Color(0xFF7B2CBF),
        onTap: _busy ? null : () => setState(() => _emailMode = true),
      ),
      const SizedBox(height: 10),
      ChunkyButton(
        label: 'Play as guest',
        icon: Icons.person_outline_rounded,
        color: const Color(0xFF38B000),
        onTap: _busy ? null : () => _run(auth.playAsGuest),
      ),
      const SizedBox(height: 8),
      Text('Guests can save their progress to an account later.',
          style: fun(18, color: const Color(0xFF777799), weight: FontWeight.w500)),
      _errorText(),
    ]);
  }

  Widget _emailPanel() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      EmailForm(
        busy: _busy,
        onSignIn: (e, p) => _run(() => auth.signInWithEmail(e, p)),
        onCreate: (e, p) => _run(() => auth.createEmailAccount(e, p)),
        onReset: (e) => _run(() async {
          await auth.resetPassword(e);
          if (mounted) setState(() => _error = 'Password reset email sent to $e.');
        }),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy ? null : () => setState(() => _emailMode = false),
        child: Text('Back', style: fun(22, color: const Color(0xFF3A0CA3))),
      ),
      _errorText(),
    ]);
  }

  Widget _errorText() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_error!,
              textAlign: TextAlign.center, style: fun(20, color: const Color(0xFFD00000), weight: FontWeight.w600)),
        );
}

/// Email + password fields with sign-in / create-account / reset buttons.
/// [onSignIn] is optional so the same form can be used to upgrade a guest.
class EmailForm extends StatefulWidget {
  final bool busy;
  final void Function(String email, String password)? onSignIn;
  final void Function(String email, String password) onCreate;
  final void Function(String email)? onReset;
  final String createLabel;
  const EmailForm({
    super.key,
    required this.busy,
    required this.onCreate,
    this.onSignIn,
    this.onReset,
    this.createLabel = 'Create account',
  });

  @override
  State<EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<EmailForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  InputDecoration _deco(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        hintStyle: fun(26, color: Colors.black26),
        prefixIcon: Icon(icon, size: 30),
        filled: true,
        fillColor: const Color(0xFFFFF3E0),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final ready = !widget.busy && _email.text.contains('@') && _password.text.length >= 6;
    final style = fun(26, color: const Color(0xFF241A4A));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(
        controller: _email,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        style: style,
        onChanged: (_) => setState(() {}),
        decoration: _deco('Email', Icons.email_rounded),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: true,
        autofillHints: const [AutofillHints.password],
        style: style,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (ready) (widget.onSignIn ?? widget.onCreate)(_email.text, _password.text);
        },
        decoration: _deco('Password (6+ characters)', Icons.lock_rounded),
      ),
      const SizedBox(height: 18),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (widget.onSignIn != null) ...[
          ChunkyButton(
            label: 'Sign in',
            color: const Color(0xFF38B000),
            fontSize: 24,
            onTap: ready ? () => widget.onSignIn!(_email.text, _password.text) : null,
          ),
          const SizedBox(width: 14),
        ],
        ChunkyButton(
          label: widget.createLabel,
          color: const Color(0xFF4361EE),
          fontSize: 24,
          onTap: ready ? () => widget.onCreate(_email.text, _password.text) : null,
        ),
      ]),
      if (widget.onReset != null)
        TextButton(
          onPressed: !widget.busy && _email.text.contains('@') ? () => widget.onReset!(_email.text) : null,
          child: Text('Forgot password?', style: fun(20, color: const Color(0xFF7B2CBF), weight: FontWeight.w500)),
        ),
    ]);
  }
}
