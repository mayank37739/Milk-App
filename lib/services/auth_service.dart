import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static const _serverClientId =
      '681515062083-m4mqeircp2620ij05rtlf2cj86avsbko.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  bool _initialized = false;

  Future<UserCredential?> signInWithGoogle() async {
    try {
      if (!_initialized) {
        await _googleSignIn.initialize(serverClientId: _serverClientId);
        _initialized = true;
      }

      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      final authorization = await googleUser.authorizationClient
          .authorizationForScopes(const <String>['email']);
      final accessToken = authorization?.accessToken;
      final credential = GoogleAuthProvider.credential(
        accessToken: accessToken,
        idToken: googleAuth.idToken,
      );
      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (error) {
      debugPrint('Google sign-in failed: $error');
      return null;
    }
  }
}