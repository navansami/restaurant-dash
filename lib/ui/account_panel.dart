import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'auth_gate.dart';
import 'common.dart';
import 'sign_in_screen.dart' show EmailForm;

/// Small button on the map showing who is signed in (and Premium status).
class AccountButton extends StatelessWidget {
  final AppServices app;
  final VoidCallback onTap;
  const AccountButton({super.key, required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app.auth, app.profile]),
      builder: (_, _) => ChunkyButton(
        label: app.profile.isPremium ? '${app.auth.shortLabel}  ·  PRO' : app.auth.shortLabel,
        icon: app.auth.isGuest ? Icons.person_outline_rounded : Icons.verified_user_rounded,
        color: app.auth.isGuest ? const Color(0xFFE85D04) : const Color(0xFF2D6A4F),
        fontSize: 22,
        onTap: onTap,
      ),
    );
  }
}

/// Account details: lets a guest save progress to Google/email, and sign out.
class AccountPanel extends StatefulWidget {
  final AppServices app;
  final VoidCallback onClose;
  const AccountPanel({super.key, required this.app, required this.onClose});

  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  bool _busy = false;
  bool _emailMode = false;
  bool _confirmSignOut = false;
  String? _message;

  AuthService get auth => widget.app.auth;

  Future<void> _link(Future<bool> Function() action, String what) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final ok = await action();
      if (!mounted) return;
      setState(() {
        _message = ok
            ? 'Saved! Your progress is now linked to your $what.'
            : 'That $what already has an account. Sign out and sign in with it to use that account '
                '(this guest progress stays on the guest account).';
        if (ok) _emailMode = false;
      });
      if (ok) await widget.app.save();
    } catch (e) {
      if (mounted) setState(() => _message = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await widget.app.signOut();
    if (mounted) AuthGate.restart(context, widget.app);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([auth, widget.app.profile]),
      builder: (context, _) => Container(
        color: const Color(0xAA000000),
        alignment: Alignment.center,
        child: Container(
          width: 820,
          padding: const EdgeInsets.all(36),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF2),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: const Color(0xFFFFD60A), width: 5),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Text('Account', style: fun(44, color: const Color(0xFF3A0CA3))),
              const Spacer(),
              ChunkyButton(label: 'Close', color: const Color(0xFFE63946), fontSize: 22, onTap: widget.onClose),
            ]),
            const SizedBox(height: 12),
            _infoRow(),
            const SizedBox(height: 20),
            if (auth.isGuest) ..._guestSection() else _signedInSection(),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(_message!,
                    textAlign: TextAlign.center,
                    style: fun(20, color: const Color(0xFF9D0208), weight: FontWeight.w600)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _infoRow() {
    final p = widget.app.profile;
    return Row(children: [
      CircleAvatar(
        radius: 34,
        backgroundColor: const Color(0xFFFF8800),
        child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase(), style: fun(34)),
      ),
      const SizedBox(width: 18),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Chef ${p.name}', style: fun(30, color: const Color(0xFF241A4A))),
          Text(auth.isGuest ? 'Guest account: progress is only on this device' : 'Signed in as ${auth.accountLabel}',
              style: fun(20, color: const Color(0xFF555577), weight: FontWeight.w500)),
          SelectableText('Player ID: ${auth.user?.uid ?? ''}',
              style: fun(16, color: const Color(0xFF999999), weight: FontWeight.w400)),
        ]),
      ),
      if (p.isPremium)
        const Pill(
          color: Color(0xFFFFB703),
          child: Row(children: [
            Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 28),
            SizedBox(width: 6),
            Text('PRO', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          ]),
        ),
    ]);
  }

  List<Widget> _guestSection() {
    if (_emailMode) {
      return [
        EmailForm(
          busy: _busy,
          createLabel: 'Save to this email',
          onCreate: (e, p) => _link(() => auth.linkEmail(e, p), 'email'),
        ),
        TextButton(
          onPressed: _busy ? null : () => setState(() => _emailMode = false),
          child: Text('Back', style: fun(22, color: const Color(0xFF3A0CA3))),
        ),
      ];
    }
    return [
      Text('Save your progress so you never lose it, and play on any device:',
          style: fun(22, color: const Color(0xFF241A4A), weight: FontWeight.w500)),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        ChunkyButton(
          label: 'Save with Google',
          icon: Icons.g_mobiledata_rounded,
          color: const Color(0xFF4361EE),
          fontSize: 24,
          onTap: _busy ? null : () => _link(auth.linkGoogle, 'Google account'),
        ),
        const SizedBox(width: 14),
        ChunkyButton(
          label: 'Save with email',
          icon: Icons.email_rounded,
          color: const Color(0xFF7B2CBF),
          fontSize: 24,
          onTap: _busy ? null : () => setState(() => _emailMode = true),
        ),
      ]),
      const SizedBox(height: 18),
      _signOutButton(
          warning: 'Signing out of a guest account deletes access to its progress for good. Sign out anyway?'),
    ];
  }

  Widget _signedInSection() => _signOutButton(warning: 'Sign out of ${auth.accountLabel}?');

  Widget _signOutButton({required String warning}) {
    if (!_confirmSignOut) {
      return TextButton(
        onPressed: _busy ? null : () => setState(() => _confirmSignOut = true),
        child: Text('Sign out', style: fun(22, color: const Color(0xFFD00000))),
      );
    }
    return Column(children: [
      Text(warning, textAlign: TextAlign.center, style: fun(20, color: const Color(0xFFD00000))),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        ChunkyButton(label: 'Sign out', color: const Color(0xFFD00000), fontSize: 22, onTap: _busy ? null : _signOut),
        const SizedBox(width: 14),
        ChunkyButton(
          label: 'Cancel',
          color: const Color(0xFF6C757D),
          fontSize: 22,
          onTap: () => setState(() => _confirmSignOut = false),
        ),
      ]),
    ]);
  }
}
