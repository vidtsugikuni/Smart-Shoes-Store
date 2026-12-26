import 'package:flutter/foundation.dart';
import '../core/errors/app_exception.dart';
import '../models/category.dart';
import '../services/firestore_service.dart';
import '../utils/sample_data.dart';

/// Manages shoe categories for customer browsing and admin CRUD.
class CategoryProvider extends ChangeNotifier {
  final FirestoreService? _firestore;

  List<ShoeCategory> categories = [];
  bool loading = false;
  bool usingDemoData = false;
  String? errorMessage;

  CategoryProvider(
      {FirestoreService? firestoreService, bool enableFirebase = true})
      : _firestore = enableFirebase
            ? (firestoreService ?? FirestoreService())
            : firestoreService;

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
    try {
      categories = await _firestore.fetchCategories(activeOnly: activeOnly);
      usingDemoData = false;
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

  Future<void> save(ShoeCategory category) async {
    if (_firestore == null) return;
    try {
      await _firestore.saveCategory(category);
      await load(activeOnly: false);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> delete(String id) async {
    if (_firestore == null) return;
    try {
      await _firestore.deleteCategory(id);
      await load(activeOnly: false);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
