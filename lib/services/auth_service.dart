import 'package:firebase_auth/firebase_auth.dart';

/// Minimal auth wrapper to keep UI clean (KISS) and reusable (DRY)
class AuthService {
  AuthService._();
  static final I = AuthService._();

  final _auth = FirebaseAuth.instance;

  Stream<User?> get changes => _auth.authStateChanges();
  User? get current => _auth.currentUser;

  Future<UserCredential> signIn({required String email, required String password}) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> signUp({required String email, required String password}) {
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  Future<void> signOut() => _auth.signOut();
}
