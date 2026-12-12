import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/errors/app_exception.dart';
import '../utils/sample_data.dart';

/// Populates Firestore with starter categories and sample shoe products.
class SeedService {
  final FirebaseFirestore _db;

  SeedService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  Future<void> seedSampleData({bool overwrite = false}) async {
    try {
      final batch = _db.batch();

      for (final category in SampleData.categories) {
        final ref = _db.collection('categories').doc(category.id);
        if (overwrite) {
          batch.set(ref, category.toMap(), SetOptions(merge: true));
        } else {
          final existing = await ref.get();
          if (!existing.exists) {
            batch.set(ref, category.toMap());
          }
        }
      }

      for (final product in SampleData.products) {
        final ref = _db.collection('products').doc(product.id);
        if (overwrite) {
          batch.set(ref, product.toMap(), SetOptions(merge: true));
        } else {
          final existing = await ref.get();
          if (!existing.exists) {
            batch.set(ref, product.toMap());
          }
        }
      }

      await batch.commit();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
