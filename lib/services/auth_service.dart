import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'bg_service.dart';
import 'user_service.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static User? get user => _auth.currentUser;
  static Stream<User?> get changes => _auth.authStateChanges();

  static const _domain = 'nextboard.uz';
  static final usernameRe = RegExp(r'^[a-z0-9_.]{3,20}$');
  static String _mail(String username) => '${username.trim().toLowerCase()}@$_domain';

  /// Akkaunt username'ini qaytaradi (email bo'lmasa null)
  static String? usernameOf(User? u) {
    final e = u?.email;
    if (e != null && e.endsWith('@$_domain')) return e.substring(0, e.length - _domain.length - 1);
    return null;
  }

  /// Google orqali kirgan akkauntmi (faqat shunday akkauntlar username'ini o'zgartira oladi)
  /// Admin: faqat shu Google akkaunt (email tasdiqlangan). Firestore rules ham shuni tekshiradi.
  static const adminEmail = 'hayitboyevshax@gmail.com';
  static bool get isAdmin {
    final u = _auth.currentUser;
    return u != null && u.emailVerified && (u.email ?? '').toLowerCase() == adminEmail;
  }

  static bool get isGoogle =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  static Future<void> signIn(String username, String pass) =>
      _auth.signInWithEmailAndPassword(email: _mail(username), password: pass);

  static Future<void> register(String name, String username, String pass, {String? country}) async {
    final c = await _auth.createUserWithEmailAndPassword(email: _mail(username), password: pass);
    final nm = name.trim().isEmpty ? username.trim() : name.trim();
    await c.user!.updateDisplayName(nm);
    await UserService.ensure(c.user!, name: nm, country: country);
  }

  static Future<void> google() async {
    final g = await GoogleSignIn().signIn();
    if (g == null) return;
    final a = await g.authentication;
    final cred = GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken);
    await _auth.signInWithCredential(cred);
  }

  static Future<void> guest() => _auth.signInAnonymously();

  static Future<void> signOut() async {
    await BgService.stop();
    try { await GoogleSignIn().signOut(); } catch (_) {}
    await _auth.signOut();
  }

  static String errorText(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email': return 'Username noto\u2018g\u2018ri kiritilgan';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential': return 'Username yoki parol noto\u2018g\u2018ri';
        case 'email-already-in-use': return 'Bu username band, boshqasini tanlang';
        case 'weak-password': return 'Parol kamida 6 ta belgidan iborat bo\u2018lsin';
        case 'network-request-failed': return 'Internet aloqasi yo\u2018q';
        case 'operation-not-allowed': return 'Bu kirish usuli Firebase\u2019da yoqilmagan';
        case 'too-many-requests': return 'Juda ko\u2018p urinish. Birozdan so\u2018ng qayta urining';
      }
      return 'Xatolik: ${e.code}';
    }
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Firestore ruxsat bermadi (rules e‘lon qilinmagan)';
        case 'failed-precondition':
          return 'Firestore indeks kerak: ${e.message ?? ''}';
        case 'unavailable':
        case 'network-request-failed':
          return 'Internet aloqasi yo‘q';
      }
      return '${e.code}';
    }
    final s = e.toString();
    if (s.contains('ApiException: 10') || s.contains('sign_in_failed')) {
      return 'Google kirish sozlanmagan (SHA-1 / google-services.json)';
    }
    if (s.contains('network_error')) return 'Internet aloqasi yo\u2018q';
    return 'Xatolik yuz berdi';
  }
}
