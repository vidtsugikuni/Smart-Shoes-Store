import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';
import '../models/category.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../utils/sample_data.dart';

/// Manages shoe categories for customer browsing and admin CRUD.
class CategoryProvider extends ChangeNotifier {
  final FirestoreService? _firestore;
  final StorageService? _storage;

  List<ShoeCategory> categories = [];
  bool loading = false;
  bool usingDemoData = false;
  String? errorMessage;
  int _categoryRevision = 0;
  final Set<String> _deletingIds = {};
  bool isDeleting(String id) => _deletingIds.contains(id);

  CategoryProvider({
    FirestoreService? firestoreService,
    StorageService? storageService,
    bool enableFirebase = true,
  })  : _firestore = enableFirebase
            ? (firestoreService ?? FirestoreService())
            : firestoreService,
        _storage = enableFirebase
            ? (storageService ?? StorageService())
            : storageService;

  List<ShoeCategory> get activeCategories =>
      categories.where((c) => c.active).toList();

  ShoeCategory? findById(String id) {
    for (final cat in categories) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  Future<void> load({bool activeOnly = true}) async {
    if (_firestore == null) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    final revision = _categoryRevision;
    try {
      final result = await _firestore.fetchCategories(activeOnly: activeOnly);
      if (revision == _categoryRevision) {
        categories = result;
        usingDemoData = false;
      }
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void loadDemoCategories() {
    categories = List<ShoeCategory>.from(SampleData.categories);
    usingDemoData = true;
    notifyListeners();
  }

  Future<void> save(
    ShoeCategory category, {
    XFile? newImageFile,
    bool removeExistingImage = false,
    void Function(double progress)? onUploadProgress,
  }) async {
    if (_firestore == null) return;
    try {
      final docId = category.id.isEmpty
          ? category.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          : category.id;
      final safeId = docId.isEmpty ? const Uuid().v4().substring(0, 8) : docId;

      final previousUrl = category.imageUrl;
      final previousPublicId = category.imagePublicId;
      String nextUrl = removeExistingImage ? '' : previousUrl;
      String nextPublicId = removeExistingImage ? '' : previousPublicId;

      UploadedImage? newlyUploaded;
      if (newImageFile != null && _storage != null) {
        final uploaded = await _storage.uploadCategoryImage(
          categoryId: safeId,
          file: newImageFile,
          onProgress: onUploadProgress,
        );
        newlyUploaded = uploaded;
        nextUrl = uploaded.secureUrl;
        nextPublicId = uploaded.publicId;
      }

      final toSave = category.copyWith(
        id: safeId,
        imageUrl: nextUrl,
        imagePublicId: nextPublicId,
      );
      try {
        await _firestore.saveCategory(toSave);
      } catch (e) {
        // Roll back newly uploaded category image if Firestore save fails.
        if (newlyUploaded != null && _storage != null) {
          await _storage
              .deleteImage(
                imageUrl: newlyUploaded.secureUrl,
                publicId: newlyUploaded.publicId,
                target: 'category',
                entityId: safeId,
              )
              .catchError((_) {});
        }
        rethrow;
      }

      final shouldDeletePrevious = previousUrl.isNotEmpty &&
          (removeExistingImage || newImageFile != null) &&
          previousUrl != nextUrl;
      if (shouldDeletePrevious && _storage != null) {
        await _storage
            .deleteImage(
              imageUrl: previousUrl,
              publicId: previousPublicId,
              target: 'category',
              entityId: safeId,
            )
            .catchError((_) {});
      }

      await load(activeOnly: false);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  /// Returns false only when the category was removed but media cleanup failed.
  Future<bool> delete(String id) async {
    if (_firestore == null) {
      throw const AppException('Database is unavailable. Category was not deleted.');
    }
    if (!_deletingIds.add(id)) {
      throw const AppException('This category is already being deleted.');
    }
    notifyListeners();
    try {
      final existing = findById(id);
      await _firestore.deleteCategory(id);
      _categoryRevision++;
      categories = categories.where((c) => c.id != id).toList();
      errorMessage = null;
      notifyListeners();
      if (existing != null && existing.imageUrl.isNotEmpty && _storage != null) {
        try {
          await _storage.deleteImage(
            imageUrl: existing.imageUrl,
            publicId: existing.imagePublicId,
            target: 'category',
            entityId: existing.id,
          );
        } catch (_) {
          return false;
        }
      }
      return true;
    } catch (e) {
      throw AppException.fromError(e);
    } finally {
      _deletingIds.remove(id);
      notifyListeners();
    }
  }
}
