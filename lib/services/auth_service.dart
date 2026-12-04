import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Signs players in. Everyone starts as a guest (anonymous account) or signs
/// in with Google or email. A guest can later "save their progress" by
/// linking Google or email to the same account, so nothing is lost.
class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth;
  AuthService([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance {
    _auth.userChanges().listen((_) => notifyListeners());
  }

  User? get user => _auth.currentUser;
  bool get signedIn => user != null;
  bool get isGuest => user?.isAnonymous ?? false;
  String get uid => user!.uid;

  /// A short label for the account pill, e.g. "Guest" or the email.
  String get accountLabel {
    final u = user;
    if (u == null) return 'Signed out';
    if (u.isAnonymous) return 'Guest';
    return u.email ?? u.displayName ?? 'Player';
  }

  /// A compact label for buttons: the part before the @, at most 16 characters.
  String get shortLabel {
    var s = accountLabel.split('@').first;
    if (s.length > 16) s = '${s.substring(0, 15)}…';
    return s;
  }

  /// First name from the Google profile, used to pre-fill the chef's name.
  String? get suggestedName {
    final n = user?.displayName?.trim();
    if (n == null || n.isEmpty) return null;
    return n.split(' ').first;
  }

  Future<void> playAsGuest() => _auth.signInAnonymously();

  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    if (kIsWeb) {
      await _auth.signInWithPopup(provider);
    } else {
      await _auth.signInWithProvider(provider);
    }
  }

  Future<void> signInWithEmail(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> createEmailAccount(String email, String password) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> resetPassword(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  /// Turns the guest account into a Google account, keeping its progress.
  /// Returns false if that Google account already exists (the caller can then
  /// offer to switch to it instead).
  Future<bool> linkGoogle() async {
    final provider = GoogleAuthProvider();
    try {
      if (kIsWeb) {
        await user!.linkWithPopup(provider);
      } else {
        await user!.linkWithProvider(provider);
      }
      await user!.reload();
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') return false;
      rethrow;
    }
  }

  /// Turns the guest account into an email account, keeping its progress.
  Future<bool> linkEmail(String email, String password) async {
    try {
      await user!.linkWithCredential(EmailAuthProvider.credential(email: email.trim(), password: password));
      await user!.reload();
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') return false;
      rethrow;
    }
  }

  Future<void> signOut() => _auth.signOut();
}

/// Turns Firebase error codes into friendly messages.
String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address doesn\'t look right.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'An account with that email already exists. Try signing in.';
      case 'weak-password':
        return 'Pick a password with at least 6 characters.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Sign-in was cancelled.';
      case 'popup-blocked':
        return 'Your browser blocked the sign-in popup. Allow popups and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'too-many-requests':
        return 'Too many tries. Wait a moment and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method isn\'t switched on in Firebase yet.';
    }
    return e.message ?? 'Sign-in failed (${e.code}).';
  }
  return 'Something went wrong: $e';
}
