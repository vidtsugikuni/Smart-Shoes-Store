import 'package:firebase_auth/firebase_auth.dart';

/// User-friendly exception wrapper for Firebase and validation errors.
class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  factory AppException.fromError(Object error) {
    if (error is AppException) return error;
    if (error is FirebaseAuthException) {
      return AppException(_mapAuthCode(error.code, error.message),
          code: error.code);
    }
    if (error is FirebaseException) {
      return AppException(error.message ?? 'A cloud database error occurred.',
          code: error.code);
    }
    final raw = error.toString().replaceFirst('Exception: ', '');
    return AppException(raw.isEmpty ? 'An unexpected error occurred.' : raw);
  }

  static String _mapAuthCode(String code, String? fallback) {
    switch (code) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return fallback ?? 'Authentication failed. Please try again.';
    }
  }

  @override
  String toString() => message;
}
