import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';

/// Handles uploading product images to Firebase Storage on mobile and web.
class StorageService {
  final FirebaseStorage _storage;

  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  Future<String> uploadProductImage({
    required String productId,
    required XFile file,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      final ext = _resolveExtension(file.name);
      final fileName = '${const Uuid().v4()}.$ext';
      final folder = productId.isEmpty ? 'temp' : productId;
      final ref = _storage.ref().child('products/$folder/$fileName');

      final metadata = SettableMetadata(
        contentType: _mimeType(ext),
      );

      final task = await ref.putData(bytes, metadata);
      return await task.ref.getDownloadURL();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<String>> uploadMultipleProductImages({
    required String productId,
    required List<XFile> files,
  }) async {
    final urls = <String>[];
    for (final file in files) {
      final url = await uploadProductImage(productId: productId, file: file);
      urls.add(url);
    }
    return urls;
  }

  String _resolveExtension(String name) {
    final parts = name.toLowerCase().split('.');
    if (parts.length < 2) return 'jpg';
    final ext = parts.last;
    if (['jpg', 'jpeg', 'png', 'webp'].contains(ext)) return ext;
    return 'jpg';
  }

  String _mimeType(String ext) {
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
