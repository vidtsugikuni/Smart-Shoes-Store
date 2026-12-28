import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/errors/app_exception.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';

/// Manages authentication state, user profile, favorites, and admin customer list.
class AuthProvider extends ChangeNotifier {
  final AuthService? _authService;
  final FirestoreService? _firestoreService;
  final StorageService? _storageService;
  StreamSubscription<User?>? _authSub;

  AppUser? profile;
  List<AppUser> customers = [];
  bool initialized = false;
  bool loading = false;
  String? errorMessage;

  AuthProvider({
    AuthService? authService,
    FirestoreService? firestoreService,
    StorageService? storageService,
    bool listenToAuth = true,
  })  : _authService =
            listenToAuth ? (authService ?? AuthService()) : authService,
        _firestoreService = listenToAuth
            ? (firestoreService ?? FirestoreService())
            : firestoreService,
        _storageService = listenToAuth
            ? (storageService ?? StorageService())
            : storageService {
    if (listenToAuth && _authService != null) {
      _authSub = _authService.authStateChanges().listen(_handleAuthChanged);
    } else {
      initialized = true;
    }
  }

  User? get user => _authService?.currentUser;
  bool get isAuthenticated => profile != null || user != null;
  bool get isAdmin => profile?.isAdmin ?? false;
  bool get isDriver => profile?.isDriver ?? false;
  List<String> get favoriteIds => profile?.favoriteIds ?? const [];

  bool isFavorite(String productId) => favoriteIds.contains(productId);

  Future<void> _handleAuthChanged(User? firebaseUser) async {
    if (firebaseUser == null) {
      profile = null;
    } else if (_authService != null) {
      try {
        profile = await _authService.fetchUserProfile(firebaseUser.uid);
      } catch (_) {
        profile = null;
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      profile = await _authService!.login(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      initialized = true;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loginAsAdmin({
    required String email,
    required String password,
  }) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final loggedIn = await _authService!.login(
        email: email,
        password: password,
        rememberMe: true,
      );
      if (!loggedIn.isAdmin) {
        await _authService.logout();
        profile = null;
        throw const AppException(
          'Access denied. Administrator role is required for the web dashboard.',
        );
      }
      profile = loggedIn;
      initialized = true;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    loading = true;
    errorMessage = null;
    notifyListeners();
    try {
      profile = await _authService!.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
      );
      initialized = true;
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _authService!.sendPasswordResetEmail(email);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _authService!.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    if (profile == null) return;
    final updated = profile!.copyWith(
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
    );
    profile = updated;
    notifyListeners();
    if (_authService != null) {
      await _authService.updateUserProfile(updated);
    }
  }

  /// Uploads, replaces, or removes the signed-in user's own Cloudinary profile avatar.
  Future<void> updateProfilePhoto({
    XFile? newPhotoFile,
    bool removePhoto = false,
    void Function(double progress)? onUploadProgress,
  }) async {
    final current = profile;
    if (current == null) {
      throw const AppException('Please sign in to manage your profile photo.');
    }
    final storage = _storageService ?? StorageService();
    final previousUrl = current.photoUrl;
    final previousPublicId = current.photoPublicId;

    String nextUrl = removePhoto ? '' : previousUrl;
    String nextPublicId = removePhoto ? '' : previousPublicId;

    UploadedImage? newlyUploaded;
    if (newPhotoFile != null) {
      final uploaded = await storage.uploadUserProfileImage(
        userId: current.id,
        file: newPhotoFile,
        onProgress: onUploadProgress,
      );
      newlyUploaded = uploaded;
      nextUrl = uploaded.secureUrl;
      nextPublicId = uploaded.publicId;
    }

    final updated = current.copyWith(
      photoUrl: nextUrl,
      photoPublicId: nextPublicId,
    );
    if (_authService != null) {
      try {
        await _authService.updateUserProfile(updated);
      } catch (e) {
        if (newlyUploaded != null) {
          await storage
              .deleteImage(
                imageUrl: newlyUploaded.secureUrl,
                publicId: newlyUploaded.publicId,
                target: 'profile',
                entityId: current.id,
              )
              .catchError((_) {});
        }
        rethrow;
      }
    }
    profile = updated;
    notifyListeners();

    if (previousUrl.isNotEmpty &&
        (removePhoto || newPhotoFile != null) &&
        previousUrl != nextUrl) {
      await storage
          .deleteImage(
            imageUrl: previousUrl,
            publicId: previousPublicId,
            target: 'profile',
            entityId: current.id,
          )
          .catchError((_) {});
    }
  }

  Future<void> toggleFavorite(String productId) async {
    if (profile == null) return;
    final updatedIds = List<String>.from(profile!.favoriteIds);
    if (updatedIds.contains(productId)) {
      updatedIds.remove(productId);
    } else {
      updatedIds.add(productId);
    }
    profile = profile!.copyWith(favoriteIds: updatedIds);
    notifyListeners();
    if (_authService != null) {
      await _authService.updateFavorites(profile!.id, updatedIds);
    }
  }

  Future<void> loadCustomers() async {
    if (_firestoreService == null) return;
    try {
      customers = await _firestoreService.fetchCustomers();
      notifyListeners();
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
      notifyListeners();
    }
  }

  void updateCustomerRoleLocally(String userId, String role) {
    final idx = customers.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      customers[idx] = customers[idx].copyWith(role: role);
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _authService?.logout();
    profile = null;
    customers = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
