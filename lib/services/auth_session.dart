// ============================================================
// auth_session.dart
// Singleton to store the Google OAuth access token in memory.
// Used by timetable, calendar, and stress analysis features.
// ============================================================

class AuthSession {
  AuthSession._();

  /// Google OAuth access token captured at login.
  /// Populated only when the user signs in with Google.
  static String? googleAccessToken;
}
