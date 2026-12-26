import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/errors/app_exception.dart';
import '../models/app_user.dart';

/// Encapsulates Firebase Authentication and user profile persistence in Firestore.
class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? db})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<AppUser?> fetchUserProfile(String uid) async {
    try {
      final snap = await _db.collection('users').doc(uid).get();
      if (!snap.exists || snap.data() == null) return null;
      return AppUser.fromMap(uid, snap.data()!);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<AppUser> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    try {
      if (kIsWeb) {
        await _auth.setPersistence(
          rememberMe ? Persistence.LOCAL : Persistence.SESSION,
        );
      }
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user!.uid;
      final profile = await fetchUserProfile(uid);
      if (profile == null) {
        // Auto-create minimal customer profile if missing from Firestore.
        final fallback = AppUser(
          id: uid,
          name: credential.user?.displayName ?? email.split('@').first,
          email: email.trim(),
          phone: '',
          role: 'customer',
          createdAt: DateTime.now(),
        );
        await _db.collection('users').doc(uid).set(fallback.toMap());
        return fallback;
      }
      return profile;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await credential.user?.updateDisplayName(name.trim());
      final user = AppUser(
        id: credential.user!.uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        role: 'customer',
        createdAt: DateTime.now(),
      );
      await _db.collection('users').doc(user.id).set(user.toMap());
      return user;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> updateUserProfile(AppUser user) async {
    try {
      await _db.collection('users').doc(user.id).set(
        {
          'name': user.name,
          'phone': user.phone,
          'address': user.address,
          'photoUrl': user.photoUrl,
          'photoPublicId': user.photoPublicId,
          'favoriteIds': user.favoriteIds,
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> updateFavorites(String uid, List<String> favoriteIds) async {
    try {
      await _db.collection('users').doc(uid).set(
        {'favoriteIds': favoriteIds},
        SetOptions(merge: true),
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Securely rotates the signed-in user's password after re-authenticating.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const AppException('No authenticated user session found.');
    }
    if (newPassword.length < 8) {
      throw const AppException(
        'New password must be at least 8 characters long.',
      );
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}
