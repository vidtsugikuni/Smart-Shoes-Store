import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';
import '../models/product.dart';
import '../models/store_order.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../utils/sample_data.dart';

enum ProductSort { featured, priceLowToHigh, priceHighToLow, topRated, newest }

/// Manages shoe catalog, search/category/price filtering, reviews, and admin CRUD.
class ProductProvider extends ChangeNotifier {
  final FirestoreService? _firestore;
  final StorageService? _storage;

  List<ShoeProduct> products = [];
  bool loading = false;
  bool usingDemoData = false;
  String? errorMessage;
  int _catalogRevision = 0;
  final Set<String> _deletingIds = {};
  bool isDeleting(String id) => _deletingIds.contains(id);

  String search = '';
  String categoryId = '';
  String brand = '';
  String sizeFilter = '';
  String colorFilter = '';
  bool inStockOnly = false;
  double? minPrice;
  double? maxPrice;
  ProductSort sortBy = ProductSort.featured;

  ProductProvider({
    FirestoreService? firestoreService,
    StorageService? storageService,
    bool enableFirebase = true,
  })  : _firestore = enableFirebase
            ? (firestoreService ?? FirestoreService())
            : firestoreService,
        _storage = enableFirebase
            ? (storageService ?? StorageService())
            : storageService;

  double get maxCatalogPrice {
    if (products.isEmpty) return 300;
    final highest =
        products.map((p) => p.price).reduce((a, b) => a > b ? a : b);
    return highest < 50 ? 100 : (highest / 50).ceil() * 50.0;
  }

  List<ShoeProduct> get filtered {
    final query = search.trim().toLowerCase();
    final results = products.where((p) {
      if (!p.active) return false;
      final matchesText = query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.brand.toLowerCase().contains(query) ||
          p.description.toLowerCase().contains(query);
      final matchesCategory = categoryId.isEmpty || p.categoryId == categoryId;
      final matchesBrand =
          brand.isEmpty || p.brand.toLowerCase() == brand.toLowerCase();
      final matchesSize = sizeFilter.isEmpty || p.sizes.contains(sizeFilter);
      final matchesColor = colorFilter.isEmpty ||
          p.colors.any(
            (c) => c.toLowerCase() == colorFilter.toLowerCase(),
          );
      final matchesStock = !inStockOnly || p.stock > 0;
      final matchesMin = minPrice == null || p.price >= minPrice!;
      final matchesMax = maxPrice == null || p.price <= maxPrice!;
      return matchesText &&
          matchesCategory &&
          matchesBrand &&
          matchesSize &&
          matchesColor &&
          matchesStock &&
          matchesMin &&
          matchesMax;
    }).toList();

    switch (sortBy) {
      case ProductSort.priceLowToHigh:
        results.sort((a, b) => a.price.compareTo(b.price));
        break;
      case ProductSort.priceHighToLow:
        results.sort((a, b) => b.price.compareTo(a.price));
        break;
      case ProductSort.topRated:
        results.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case ProductSort.newest:
        results.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case ProductSort.featured:
        results.sort((a, b) {
          final f = (b.featured ? 1 : 0).compareTo(a.featured ? 1 : 0);
          if (f != 0) return f;
          return b.rating.compareTo(a.rating);
        });
        break;
    }
    return results;
  }

  List<ShoeProduct> get newArrivals {
    final items = products.where((p) => p.active && p.isNewArrival).toList();
    return items.isNotEmpty
        ? items
        : products.where((p) => p.active).take(6).toList();
  }

  List<ShoeProduct> get popularProducts {
    final items = products.where((p) => p.active && p.isPopular).toList();
    return items.isNotEmpty
        ? items
        : products.where((p) => p.active).take(6).toList();
  }

  List<ShoeProduct> get featuredProducts {
    final items = products.where((p) => p.active && p.featured).toList();
    return items.isNotEmpty
        ? items
        : products.where((p) => p.active).take(6).toList();
  }

  List<String> get brands {
    final set = <String>{};
    for (final p in products) {
      if (p.active && p.brand.trim().isNotEmpty) {
        set.add(p.brand.trim());
      }
    }
    return set.toList()..sort();
  }

  List<ShoeProduct> relatedTo(ShoeProduct product, {int limit = 6}) {
    final sameCategoryOrBrand = products.where(
      (p) =>
          p.active &&
          p.id != product.id &&
          (p.categoryId == product.categoryId || p.brand == product.brand),
    );
    return sameCategoryOrBrand.take(limit).toList();
  }

  List<ShoeProduct> lowStockProducts({int threshold = 15}) {
    final list = products
        .where((p) => p.active && p.stock <= threshold)
        .toList()
      ..sort((a, b) => a.stock.compareTo(b.stock));
    return list;
  }

  int countForCategory(String catId) =>
      products.where((p) => p.active && p.categoryId == catId).length;

  ShoeProduct? findById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> load({bool activeOnly = true}) async {
    if (_firestore == null) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    final revision = _catalogRevision;
    try {
      final result = await _firestore.fetchProducts(activeOnly: activeOnly);
      if (revision == _catalogRevision) {
        products = result;
        usingDemoData = false;
      }
    } catch (e) {
      errorMessage = AppException.fromError(e).message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void loadDemoProducts() {
    products = List<ShoeProduct>.from(SampleData.products);
    usingDemoData = true;
    notifyListeners();
  }

  Future<void> save(
    ShoeProduct product, {
    List<XFile> newImageFiles = const [],
    List<String> removedImageUrls = const [],
    void Function(double progress)? onUploadProgress,
  }) async {
    if (_firestore == null) return;
    try {
      final docId =
          product.id.isEmpty ? const Uuid().v4().substring(0, 12) : product.id;
      final uploadedUrls = <String>[];
      final updatedPublicIds = Map<String, String>.from(product.imagePublicIds);
      final removedPublicIds = <String, String>{};
      for (final url in removedImageUrls) {
        final pid = updatedPublicIds.remove(url);
        if (pid != null && pid.isNotEmpty) {
          removedPublicIds[url] = pid;
        }
      }

      final uploadedAssets = <UploadedImage>[];
      if (newImageFiles.isNotEmpty && _storage != null) {
        final uploads = await _storage.uploadMultipleProductImages(
          productId: docId,
          files: newImageFiles,
          onProgress: onUploadProgress,
        );
        uploadedAssets.addAll(uploads);
        for (final up in uploads) {
          uploadedUrls.add(up.secureUrl);
          updatedPublicIds[up.secureUrl] = up.publicId;
        }
      }

      final mergedImages = [...product.images, ...uploadedUrls];
      final toSave = product.copyWith(
        id: docId,
        images: mergedImages,
        imagePublicIds: updatedPublicIds,
      );
      try {
        await _firestore.saveProduct(toSave);
      } catch (e) {
        // Roll back newly uploaded Cloudinary assets if Firestore write fails.
        if (_storage != null) {
          for (final asset in uploadedAssets) {
            await _storage
                .deleteImage(
                  imageUrl: asset.secureUrl,
                  publicId: asset.publicId,
                  target: 'product',
                  entityId: docId,
                )
                .catchError((_) {});
          }
        }
        rethrow;
      }

      if (_storage != null) {
        for (final url in removedImageUrls) {
          await _storage
              .deleteImage(
                imageUrl: url,
                publicId: removedPublicIds[url],
                target: 'product',
                entityId: docId,
              )
              .catchError((_) {});
        }
      }

      await load(activeOnly: false);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> delete(String id) async {
    if (_firestore == null) {
      throw const AppException('Database is unavailable. Product was not deleted.');
    }
    if (!_deletingIds.add(id)) {
      throw const AppException('This product is already being deleted.');
    }
    notifyListeners();
    try {
      await _firestore.deleteProduct(id);
      // A soft delete removes the listing, not its historical Cloudinary images.
      // A pending refresh must not reinsert the deleted product.
      _catalogRevision++;
      products = products.where((p) => p.id != id).toList();
      errorMessage = null;
      notifyListeners();
    } catch (e) {
      throw AppException.fromError(e);
    } finally {
      _deletingIds.remove(id);
      notifyListeners();
    }
  }

  Future<void> addReview({
    required ShoeProduct product,
    required String userId,
    required String userName,
    required double rating,
    required String comment,
  }) async {
    final review = ProductReview(
      id: const Uuid().v4().substring(0, 8),
      userId: userId,
      userName: userName,
      rating: rating,
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    final updatedReviews = [review, ...product.reviews];
    final avg = updatedReviews.fold<double>(0, (s, r) => s + r.rating) /
        updatedReviews.length;

    final idx = products.indexWhere((p) => p.id == product.id);
    if (idx != -1) {
      products[idx] = product.copyWith(
        reviews: updatedReviews,
        reviewCount: updatedReviews.length,
        rating: double.parse(avg.toStringAsFixed(1)),
      );
      notifyListeners();
    }

    if (_firestore != null && !usingDemoData) {
      await _firestore.addProductReview(product.id, updatedReviews, avg);
    }
  }

  /// Reflects purchased quantities in local product stock immediately after checkout.
  void decrementLocalStock(List<OrderItem> purchasedItems) {
    bool changed = false;
    for (final item in purchasedItems) {
      final idx = products.indexWhere((p) => p.id == item.productId);
      if (idx != -1) {
        final nextStock =
            (products[idx].stock - item.quantity).clamp(0, 999999);
        products[idx] = products[idx].copyWith(stock: nextStock);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Restores local product stock immediately after a valid order cancellation.
  void incrementLocalStock(List<OrderItem> restoredItems) {
    bool changed = false;
    for (final item in restoredItems) {
      final idx = products.indexWhere((p) => p.id == item.productId);
      if (idx != -1) {
        products[idx] =
            products[idx].copyWith(stock: products[idx].stock + item.quantity);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  Future<void> restockProduct(ShoeProduct product, int addUnits) async {
    if (addUnits <= 0) return;
    final updated = product.copyWith(stock: product.stock + addUnits);
    final idx = products.indexWhere((p) => p.id == product.id);
    if (idx != -1) {
      products[idx] = updated;
      notifyListeners();
    }
    if (_firestore != null && !usingDemoData) {
      await _firestore.saveProduct(updated);
    }
  }

  void setSearch(String value) {
    search = value;
    notifyListeners();
  }

  void setCategory(String value) {
    categoryId = value;
    notifyListeners();
  }

  void setBrand(String value) {
    brand = value;
    notifyListeners();
  }

  void setSizeFilter(String value) {
    sizeFilter = value;
    notifyListeners();
  }

  void setColorFilter(String value) {
    colorFilter = value;
    notifyListeners();
  }

  void setInStockOnly(bool value) {
    inStockOnly = value;
    notifyListeners();
  }

  void setPriceRange(double? min, double? max) {
    minPrice = min;
    maxPrice = max;
    notifyListeners();
  }

  void setSortBy(ProductSort sort) {
    sortBy = sort;
    notifyListeners();
  }

  void clearFilters() {
    search = '';
    categoryId = '';
    brand = '';
    sizeFilter = '';
    colorFilter = '';
    inStockOnly = false;
    minPrice = null;
    maxPrice = null;
    sortBy = ProductSort.featured;
    notifyListeners();
  }
}
