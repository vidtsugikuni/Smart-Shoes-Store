/// Public Cloudinary client configuration (contains NO API secrets).
///
/// Normal M3 Shoes Store launches use the public project defaults below.
/// Keep them in sync with config/cloudinary.public.json.
/// Override them at build/run time via `--dart-define` when using another backend:
/// ```bash
/// flutter run -d chrome \
///   --dart-define=CLOUDINARY_CLOUD_NAME=your_cloud_name \
///   --dart-define=CLOUDINARY_SIGNER_URL=https://your-signer.vercel.app
/// ```
class CloudinaryConfig {
  CloudinaryConfig._();

  /// Public Cloudinary cloud name (safe for client apps).
  static const String cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'bgfxrpxs',
  );

  /// Base HTTPS URL of the free-tier signing backend (`cloudinary_signer/`).
  /// Example: `https://m3-shoes-signer.vercel.app` or `http://localhost:8787`.
  static const String signerBaseUrl = String.fromEnvironment(
    'CLOUDINARY_SIGNER_URL',
    defaultValue: 'https://m3-shoes-signer.vercel.app',
  );

  static bool get hasValidCloudName =>
      cloudName.trim().isNotEmpty && cloudName.trim() != 'YOUR_CLOUD_NAME';

  static bool get hasSignerUrl => signerBaseUrl.trim().isNotEmpty;

  static bool get isConfigured => hasValidCloudName && hasSignerUrl;

  static String get normalizedSignerBaseUrl {
    final trimmed = signerBaseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }
}
