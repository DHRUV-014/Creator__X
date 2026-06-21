import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants.dart';

/// Wraps google_sign_in (v7) to perform interactive Google Sign-In and return
/// the ID token (a JWT) whose audience matches the backend's GOOGLE_CLIENT_ID.
///
/// The backend (POST /auth/google) verifies this ID token with
/// `id_token.verify_oauth2_token(..., GOOGLE_CLIENT_ID)`, so we pass the Web
/// client ID as `serverClientId` here to set the token's audience.
class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  bool _initialized = false;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: AppConstants.googleServerClientId,
    );
    _initialized = true;
  }

  /// Triggers the interactive sign-in flow and returns the Google ID token.
  ///
  /// Returns `null` if the user cancels the flow. Throws on any other error.
  Future<String?> signInGetIdToken() async {
    await _ensureInit();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw Exception('Google sign-in returned no ID token');
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Clears the cached Google account so the next sign-in shows the picker.
  Future<void> signOut() async {
    await _ensureInit();
    await GoogleSignIn.instance.signOut();
  }
}
