import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';

/// Handles validated image uploads, progress tracking, and safe deletion
/// across products, categories, and user profile folders in Firebase Storage.
class StorageService {
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const Set<String> allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const Set<String> allowedMimeTypes = {
    'image/jpeg',
    'image/jpg',
    'image/png',
    'image/webp',
  };

  final FirebaseStorage _storage;

  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  /// Validates that an image file matches supported formats (JPG, JPEG, PNG, WebP)
  /// and stays within the 5 MB limit. Returns the normalized extension.
  static String validateImageFile({
    required String fileName,
    required int byteLength,
    String? mimeType,
  }) {
    if (byteLength <= 0) {
      throw const AppException('Selected image file is empty.');
    }
    if (byteLength > maxFileSizeBytes) {
      throw const AppException(
        'Image exceeds the 5 MB size limit. Please choose a smaller file.',
      );
    }

    final normalizedMime = mimeType?.trim().toLowerCase();
    final parts = fileName.trim().toLowerCase().split('.');
    final ext = parts.length >= 2 ? parts.last : '';

    if (allowedExtensions.contains(ext)) {
      return ext;
    }

    if (normalizedMime != null && allowedMimeTypes.contains(normalizedMime)) {
      switch (normalizedMime) {
        case 'image/png':
          return 'png';
        case 'image/webp':
          return 'webp';
        default:
          return 'jpg';
      }
    }

    throw const AppException(
      'Unsupported image format. Please use JPG, JPEG, PNG, or WebP.',
    );
  }

  /// Returns true when [url] points to a Firebase Storage download URL.
  static bool isFirebaseStorageUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('firebasestorage.googleapis.com') ||
        lower.contains('firebasestorage.app') ||
        lower.startsWith('gs://');
  }

  Future<String> uploadProductImage({
    required String productId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    final folder = productId.trim().isEmpty ? 'temp' : productId.trim();
    return _uploadToPath(
      folderPath: 'products/$folder',
      file: file,
      onProgress: onProgress,
    );
  }

  Future<String> uploadCategoryImage({
    required String categoryId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    final folder = categoryId.trim().isEmpty ? 'temp' : categoryId.trim();
    return _uploadToPath(
      folderPath: 'categories/$folder',
      file: file,
      onProgress: onProgress,
    );
  }

  Future<String> uploadUserProfileImage({
    required String userId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    if (userId.trim().isEmpty) {
      throw const AppException(
          'User ID is required to upload a profile photo.');
    }
    return _uploadToPath(
      folderPath: 'users/${userId.trim()}/profile',
      file: file,
      onProgress: onProgress,
    );
  }

  Future<List<String>> uploadMultipleProductImages({
    required String productId,
    required List<XFile> files,
    void Function(double overallProgress)? onProgress,
  }) async {
    if (files.isEmpty) return const [];
    final urls = <String>[];
    final total = files.length;

    for (var i = 0; i < total; i++) {
      final url = await uploadProductImage(
        productId: productId,
        file: files[i],
        onProgress: (fileProgress) {
          onProgress?.call(((i + fileProgress) / total).clamp(0.0, 1.0));
        },
      );
      urls.add(url);
    }
    onProgress?.call(1.0);
    return urls;
  }

  /// Safely deletes a Firebase Storage file by its download URL.
  /// External HTTP URLs (such as Unsplash sample photos) are ignored safely.
  Future<void> deleteImageByUrl(String imageUrl) async {
    if (!isFirebaseStorageUrl(imageUrl)) return;
    try {
      await _storage.refFromURL(imageUrl).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      throw AppException.fromError(e);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<String> _uploadToPath({
    required String folderPath,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final Uint8List bytes = await file.readAsBytes();
      final ext = validateImageFile(
        fileName: file.name,
        byteLength: bytes.lengthInBytes,
        mimeType: file.mimeType,
      );
      final fileName = '${const Uuid().v4()}.$ext';
      final ref = _storage.ref().child('$folderPath/$fileName');

      final metadata = SettableMetadata(
        contentType: _mimeType(ext),
        cacheControl: 'public, max-age=31536000',
      );

      final uploadTask = ref.putData(bytes, metadata);
      final sub = uploadTask.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress?.call(
            (snapshot.bytesTransferred / snapshot.totalBytes).clamp(0.0, 1.0),
          );
        }
      });

      try {
        final result = await uploadTask;
        onProgress?.call(1.0);
        return await result.ref.getDownloadURL();
      } finally {
        await sub.cancel();
      }
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  static String _mimeType(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
