import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../config/cloudinary_config.dart';
import '../core/errors/app_exception.dart';

/// Result returned after a verified signed Cloudinary image upload.
class UploadedImage {
  final String secureUrl;
  final String publicId;

  const UploadedImage({
    required this.secureUrl,
    required this.publicId,
  });
}

/// Handles validated, backend-signed Cloudinary uploads, progress tracking,
/// and authenticated asset deletion for products, categories, and user profiles.
///
/// Security:
/// - Contains NO Cloudinary API secrets.
/// - Sends the signed-in user's Firebase Auth ID token to the signing backend,
///   which verifies Firebase Auth + Firestore `role == 'admin'` (or profile ownership)
///   before issuing a short-lived Cloudinary upload signature or performing deletion.
class StorageService {
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const Set<String> allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const Set<String> allowedMimeTypes = {
    'image/jpeg',
    'image/jpg',
    'image/png',
    'image/webp',
  };

  final http.Client _client;
  final String _cloudName;
  final String _signerBaseUrl;
  final Future<String?> Function()? _idTokenProvider;

  StorageService({
    http.Client? client,
    String? cloudName,
    String? signerBaseUrl,
    Future<String?> Function()? idTokenProvider,
  })  : _client = client ?? http.Client(),
        _cloudName = (cloudName ?? CloudinaryConfig.cloudName).trim(),
        _signerBaseUrl = _stripTrailingSlash(
          signerBaseUrl ?? CloudinaryConfig.signerBaseUrl,
        ),
        _idTokenProvider = idTokenProvider;

  static String _stripTrailingSlash(String value) {
    final trimmed = value.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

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

  /// Returns true when [url] points to a Cloudinary hosted asset.
  static bool isCloudinaryUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('res.cloudinary.com/');
  }

  /// Attempts to extract a Cloudinary `public_id` from a standard delivery URL
  /// when an explicit public ID map entry was not stored.
  static String? extractPublicIdFromUrl(String url) {
    if (!isCloudinaryUrl(url)) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final segments = uri.pathSegments;
    final uploadIdx = segments.indexOf('upload');
    if (uploadIdx == -1 || uploadIdx + 1 >= segments.length) return null;
    var start = uploadIdx + 1;
    // Skip optional transformation segments and version segment (e.g. v1700000000)
    while (start < segments.length &&
        (segments[start].contains(',') ||
            RegExp(r'^v\d+$').hasMatch(segments[start]))) {
      start++;
    }
    if (start >= segments.length) return null;
    final joined = segments.sublist(start).join('/');
    final dot = joined.lastIndexOf('.');
    return dot > 0 ? joined.substring(0, dot) : joined;
  }

  /// Retained alias for backwards compatibility with callers checking managed URLs.
  static bool isManagedStorageUrl(String url) => isCloudinaryUrl(url);

  Future<UploadedImage> uploadProductImage({
    required String productId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    final entity = productId.trim().isEmpty ? 'temp' : productId.trim();
    return _uploadSigned(
      target: 'product',
      entityId: entity,
      file: file,
      onProgress: onProgress,
    );
  }

  Future<List<UploadedImage>> uploadMultipleProductImages({
    required String productId,
    required List<XFile> files,
    void Function(double overallProgress)? onProgress,
  }) async {
    if (files.isEmpty) return const [];
    final results = <UploadedImage>[];
    final total = files.length;

    for (var i = 0; i < total; i++) {
      final uploaded = await uploadProductImage(
        productId: productId,
        file: files[i],
        onProgress: (fileProgress) {
          onProgress?.call(((i + fileProgress) / total).clamp(0.0, 1.0));
        },
      );
      results.add(uploaded);
    }
    onProgress?.call(1.0);
    return results;
  }

  Future<UploadedImage> uploadCategoryImage({
    required String categoryId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    final entity = categoryId.trim().isEmpty ? 'temp' : categoryId.trim();
    return _uploadSigned(
      target: 'category',
      entityId: entity,
      file: file,
      onProgress: onProgress,
    );
  }

  Future<UploadedImage> uploadUserProfileImage({
    required String userId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    if (userId.trim().isEmpty) {
      throw const AppException(
        'User ID is required to upload a profile photo.',
      );
    }
    return _uploadSigned(
      target: 'profile',
      entityId: userId.trim(),
      file: file,
      onProgress: onProgress,
    );
  }

  /// Safely deletes a Cloudinary image through the authenticated signing backend.
  /// External HTTP URLs (e.g. Unsplash sample shoes) are ignored safely.
  Future<void> deleteImage({
    required String imageUrl,
    String? publicId,
    required String target,
    required String entityId,
  }) async {
    final resolvedPublicId = (publicId != null && publicId.trim().isNotEmpty)
        ? publicId.trim()
        : extractPublicIdFromUrl(imageUrl);
    if (resolvedPublicId == null || resolvedPublicId.isEmpty) return;

    _assertConfigured();
    final idToken = await _getFirebaseIdToken();
    try {
      final response = await _client.post(
        Uri.parse('$_signerBaseUrl/api/cloudinary-delete'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'publicId': resolvedPublicId,
          'target': target,
          'entityId': entityId,
        }),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        final msg = _extractErrorMessage(response.body) ??
            'Unauthorized: You do not have permission to delete this image.';
        throw AppException(msg);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final msg = _extractErrorMessage(response.body) ??
            'Failed to delete Cloudinary image (HTTP ${response.statusCode}).';
        throw AppException(msg);
      }
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  void _assertConfigured() {
    if (_cloudName.isEmpty || _cloudName == 'YOUR_CLOUD_NAME') {
      throw const AppException(
        'Cloudinary is not configured yet. Set CLOUDINARY_CLOUD_NAME and CLOUDINARY_SIGNER_URL via --dart-define or lib/config/cloudinary_config.dart.',
      );
    }
    if (_signerBaseUrl.isEmpty) {
      throw const AppException(
        'Cloudinary signing backend URL is not configured. Deploy cloudinary_signer/ (free on Vercel/Render) and pass --dart-define=CLOUDINARY_SIGNER_URL=https://...',
      );
    }
  }

  Future<String> _getFirebaseIdToken() async {
    final token = _idTokenProvider != null
        ? await _idTokenProvider()
        : await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || token.trim().isEmpty) {
      throw const AppException(
        'Please sign in with an authorized account before uploading or deleting images.',
      );
    }
    return token.trim();
  }

  Future<UploadedImage> _uploadSigned({
    required String target,
    required String entityId,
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

      _assertConfigured();
      final idToken = await _getFirebaseIdToken();
      onProgress?.call(0.1);

      // 1. Request short-lived SHA-1 upload signature from verified backend
      // (enforces server-side RBAC, 5 MB limit, and allowed MIME types).
      final signResp = await _client.post(
        Uri.parse('$_signerBaseUrl/api/cloudinary-sign'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'target': target,
          'entityId': entityId,
          'fileSize': bytes.lengthInBytes,
          'mimeType': _mediaType(ext).mimeType,
        }),
      );

      if (signResp.statusCode == 401 || signResp.statusCode == 403) {
        final msg = _extractErrorMessage(signResp.body) ??
            'Unauthorized: Only authorized accounts can upload images here.';
        throw AppException(msg);
      }
      if (signResp.statusCode < 200 || signResp.statusCode >= 300) {
        final msg = _extractErrorMessage(signResp.body) ??
            'Could not obtain upload signature (HTTP ${signResp.statusCode}).';
        throw AppException(msg);
      }

      final signData = jsonDecode(signResp.body) as Map<String, dynamic>;
      final signedCloud = (signData['cloudName'] ?? _cloudName).toString();
      final uploadUrl = (signData['uploadUrl'] ??
              'https://api.cloudinary.com/v1_1/$signedCloud/image/upload')
          .toString();

      onProgress?.call(0.25);

      // 2. Upload image directly to Cloudinary using signed fields with progress streaming.
      final multipart = _ProgressMultipartRequest(
        'POST',
        Uri.parse(uploadUrl),
        onProgress: (sent, total) {
          if (total > 0) {
            final uploadFrac = (sent / total).clamp(0.0, 1.0);
            onProgress?.call((0.25 + uploadFrac * 0.70).clamp(0.0, 0.95));
          }
        },
      );

      multipart.fields['api_key'] = (signData['apiKey'] ?? '').toString();
      multipart.fields['timestamp'] = (signData['timestamp'] ?? '').toString();
      multipart.fields['signature'] = (signData['signature'] ?? '').toString();
      multipart.fields['folder'] = (signData['folder'] ?? '').toString();
      multipart.fields['public_id'] = (signData['publicId'] ?? '').toString();
      multipart.fields['allowed_formats'] =
          (signData['allowedFormats'] ?? 'jpg,jpeg,png,webp').toString();

      multipart.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: file.name.trim().isEmpty ? 'upload.$ext' : file.name,
          contentType: _mediaType(ext),
        ),
      );

      final streamedResp = await _client.send(multipart);
      final respBody = await streamedResp.stream.bytesToString();

      if (streamedResp.statusCode < 200 || streamedResp.statusCode >= 300) {
        final msg = _extractErrorMessage(respBody) ??
            'Cloudinary upload failed (HTTP ${streamedResp.statusCode}).';
        throw AppException(msg);
      }

      final payload = jsonDecode(respBody) as Map<String, dynamic>;
      final secureUrl = (payload['secure_url'] ?? '').toString().trim();
      final publicId = (payload['public_id'] ?? '').toString().trim();
      if (secureUrl.isEmpty || publicId.isEmpty) {
        throw const AppException(
          'Cloudinary upload succeeded but returned incomplete asset metadata.',
        );
      }

      onProgress?.call(1.0);
      return UploadedImage(secureUrl: secureUrl, publicId: publicId);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  static String? _extractErrorMessage(String body) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map<String, dynamic>) {
        final err = parsed['error'];
        if (err is String && err.trim().isNotEmpty) return err.trim();
        if (err is Map && err['message'] != null) {
          return err['message'].toString().trim();
        }
      }
    } catch (_) {
      // Ignore non-JSON error bodies.
    }
    return null;
  }

  static MediaType _mediaType(String ext) {
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      default:
        return MediaType('image', 'jpeg');
    }
  }
}

/// MultipartRequest subclass that streams request bytes and reports progress.
class _ProgressMultipartRequest extends http.MultipartRequest {
  final void Function(int bytesSent, int totalBytes) onProgress;

  _ProgressMultipartRequest(
    super.method,
    super.url, {
    required this.onProgress,
  });

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    final total = contentLength;
    int sent = 0;

    final transformer = StreamTransformer<List<int>, List<int>>.fromHandlers(
      handleData: (data, sink) {
        sent += data.length;
        onProgress(sent, total);
        sink.add(data);
      },
    );
    return http.ByteStream(byteStream.transform(transformer));
  }
}
