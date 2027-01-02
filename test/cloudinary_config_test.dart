import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smart_shoe_store/config/cloudinary_config.dart';
import 'package:smart_shoe_store/services/storage_service.dart';

void main() {
  const expectedCloud = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'bgfxrpxs',
  );
  const expectedSigner = String.fromEnvironment(
    'CLOUDINARY_SIGNER_URL',
    defaultValue: 'https://m3-shoes-signer.vercel.app',
  );

  test('Normal Flutter launch is configured; explicit defines still override', () {
    expect(CloudinaryConfig.cloudName, expectedCloud);
    expect(CloudinaryConfig.signerBaseUrl, expectedSigner);
    expect(CloudinaryConfig.isConfigured, isTrue);
  });

  test('Default StorageService sends authenticated product upload through signer',
      () async {
    final calls = <Uri>[];
    final client = MockClient((request) async {
      calls.add(request.url);
      if (request.url.path == '/api/cloudinary-sign') {
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Bearer test-admin-token');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['target'], 'product');
        expect(body['entityId'], 'qa-shoe');
        expect(body['mimeType'], 'image/png');
        expect(body['fileSize'], greaterThan(0));
        // The client must use its configured cloud if the signer omits a URL.
        return http.Response(jsonEncode({
          'apiKey': 'mock-public-key',
          'timestamp': 1700000000,
          'folder': 'm3_shoes_store/products/qa-shoe',
          'publicId': 'sample',
          'allowedFormats': 'jpg,jpeg,png,webp',
          'signature': 'mock-signature',
        }), 200);
      }
      expect(request.url.toString(),
          'https://api.cloudinary.com/v1_1/$expectedCloud/image/upload');
      expect(request.method, 'POST');
      // Multipart bodies contain binary image bytes; decode only for this
      // mock assertion, allowing malformed UTF-8 in the image payload.
      expect(utf8.decode(request.bodyBytes, allowMalformed: true),
          contains('mock-signature'));
      return http.Response(jsonEncode({
        'secure_url':
            'https://res.cloudinary.com/$expectedCloud/image/upload/sample.png',
        'public_id': 'm3_shoes_store/products/qa-shoe/sample',
      }), 200);
    });
    addTearDown(client.close);
    final storage = StorageService(
      client: client,
      idTokenProvider: () async => 'test-admin-token',
    );
    final image = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRfcAAAAASUVORK5CYII=',
      ),
      name: 'qa.png',
      mimeType: 'image/png',
    );
    final uploaded = await storage.uploadProductImage(
      productId: 'qa-shoe',
      file: image,
    );
    expect(calls.length, 2);
    expect(calls.first.toString(),
        '${CloudinaryConfig.normalizedSignerBaseUrl}/api/cloudinary-sign');
    expect(uploaded.publicId, 'm3_shoes_store/products/qa-shoe/sample');
    expect(uploaded.secureUrl, contains('res.cloudinary.com/$expectedCloud/'));
  });
}
