import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:smart_shoe_store/admin/admin_categories_screen.dart';
import 'package:smart_shoe_store/config/theme.dart';
import 'package:smart_shoe_store/providers/product_provider.dart';
import 'package:smart_shoe_store/widgets/shoe_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smart_shoe_store/models/category.dart';
import 'package:smart_shoe_store/providers/category_provider.dart';
import 'package:smart_shoe_store/services/firestore_service.dart';
import 'package:smart_shoe_store/services/storage_service.dart';

const _original = ShoeCategory(
  id: 'sneakers',
  name: 'Sneakers',
  icon: '👟',
  imageUrl: 'https://res.cloudinary.com/demo/image/upload/old.png',
  imagePublicId: 'm3_shoes_store/categories/sneakers/old',
  description: 'Streetwear',
  sortOrder: 2,
  active: false,
);

const _replacement = UploadedImage(
  secureUrl: 'https://res.cloudinary.com/demo/image/upload/new.png',
  publicId: 'm3_shoes_store/categories/sneakers/new',
);

// Mirror FirestoreService.saveCategory's merge:true behavior without
// contacting Firebase or changing any production data.
class _MergeFirestore implements FirestoreService {
  _MergeFirestore(this.events);

  final List<String> events;
  final Map<String, dynamic> document = {
    ..._original.toMap(),
    'unrelatedField': 'preserved',
  };

  @override
  Future<void> saveCategory(ShoeCategory category) async {
    events.add('save');
    document.addAll(category.toMap());
  }

  @override
  Future<List<ShoeCategory>> fetchCategories({
    bool activeOnly = true,
  }) async {
    events.add('load');
    final category = ShoeCategory.fromMap(_original.id, document);
    return activeOnly && !category.active ? [] : [category];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _RecordingStorage implements StorageService {
  _RecordingStorage(this.events);

  final List<String> events;
  final List<String> deletedPublicIds = [];
  final List<String> deletedUrls = [];

  @override
  Future<UploadedImage> uploadCategoryImage({
    required String categoryId,
    required XFile file,
    void Function(double progress)? onProgress,
  }) async {
    expect(categoryId, _original.id);
    events.add('upload');
    onProgress?.call(1);
    return _replacement;
  }

  @override
  Future<void> deleteImage({
    required String imageUrl,
    String? publicId,
    required String target,
    required String entityId,
  }) async {
    expect(target, 'category');
    expect(entityId, _original.id);
    events.add('delete');
    deletedPublicIds.add(publicId!);
    deletedUrls.add(imageUrl);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  group('Category image persistence', () {
    test('empty image fields overwrite previous values in a merge', () {
      final removed = _original.copyWith(imageUrl: '', imagePublicId: '');
      final merged = {
        ..._original.toMap(),
        'unrelatedField': 'preserved',
        ...removed.toMap(),
      };

      expect(removed.toMap(), containsPair('imageUrl', ''));
      expect(removed.toMap(), containsPair('imagePublicId', ''));
      final reloaded = ShoeCategory.fromMap(_original.id, merged);
      expect(reloaded.imageUrl, isEmpty);
      expect(reloaded.imagePublicId, isEmpty);
      expect(reloaded.icon, _original.icon);
      expect(reloaded.name, _original.name);
      expect(reloaded.description, _original.description);
      expect(reloaded.sortOrder, _original.sortOrder);
      expect(reloaded.active, _original.active);
      expect(merged['unrelatedField'], 'preserved');
    });

    test('legacy category documents without image fields still load', () {
      final legacy = ShoeCategory.fromMap('legacy', {
        'name': 'Legacy',
        'icon': '👟',
      });
      expect(legacy.imageUrl, isEmpty);
      expect(legacy.imagePublicId, isEmpty);
    });

    test('removing an image clears both references after save and reload',
        () async {
      final events = <String>[];
      final firestore = _MergeFirestore(events);
      final storage = _RecordingStorage(events);
      final provider = CategoryProvider(
        enableFirebase: false,
        firestoreService: firestore,
        storageService: storage,
      );
      addTearDown(provider.dispose);

      await provider.save(_original, removeExistingImage: true);

      expect(events, ['save', 'delete', 'load']);
      expect(firestore.document['imageUrl'], '');
      expect(firestore.document['imagePublicId'], '');
      expect(firestore.document['unrelatedField'], 'preserved');
      expect(storage.deletedPublicIds, [_original.imagePublicId]);
      expect(storage.deletedUrls, [_original.imageUrl]);
      expect(provider.findById(_original.id)!.imageUrl, isEmpty);
      expect(provider.findById(_original.id)!.imagePublicId, isEmpty);
      expect(provider.findById(_original.id)!.icon, _original.icon);
    });

    test('editing category metadata keeps an existing image', () async {
      final events = <String>[];
      final firestore = _MergeFirestore(events);
      final storage = _RecordingStorage(events);
      final provider = CategoryProvider(
        enableFirebase: false,
        firestoreService: firestore,
        storageService: storage,
      );
      addTearDown(provider.dispose);

      await provider.save(_original.copyWith(description: 'Updated'));

      final saved = provider.findById(_original.id)!;
      expect(saved.description, 'Updated');
      expect(saved.imageUrl, _original.imageUrl);
      expect(saved.imagePublicId, _original.imagePublicId);
      expect(storage.deletedPublicIds, isEmpty);
      expect(events, ['save', 'load']);
    });

    test('replacing an image persists new references and deletes the old one',
        () async {
      final events = <String>[];
      final firestore = _MergeFirestore(events);
      final storage = _RecordingStorage(events);
      final provider = CategoryProvider(
        enableFirebase: false,
        firestoreService: firestore,
        storageService: storage,
      );
      addTearDown(provider.dispose);

      await provider.save(
        _original,
        newImageFile: XFile('replacement.png'),
      );

      final saved = provider.findById(_original.id)!;
      expect(saved.imageUrl, _replacement.secureUrl);
      expect(saved.imagePublicId, _replacement.publicId);
      expect(storage.deletedUrls, [_original.imageUrl]);
      expect(storage.deletedPublicIds, [_original.imagePublicId]);
      expect(events, ['upload', 'save', 'delete', 'load']);
    });

    testWidgets('Admin removes thumbnail, saves, and refreshes fallback icon',
        (tester) async {
      final events = <String>[];
      final firestore = _MergeFirestore(events);
      final storage = _RecordingStorage(events);
      final provider = CategoryProvider(
        enableFirebase: false,
        firestoreService: firestore,
        storageService: storage,
      );
      final products = ProductProvider(enableFirebase: false);
      addTearDown(provider.dispose);
      addTearDown(products.dispose);
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await provider.load(activeOnly: false);
      events.clear();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CategoryProvider>.value(value: provider),
            ChangeNotifierProvider<ProductProvider>.value(value: products),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AdminCategoriesScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ShoeImage), findsOneWidget);
      expect(find.text(_original.name), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Edit Category'), findsOneWidget);
      final removeButton = find.byTooltip('Remove image');
      expect(removeButton, findsOneWidget);
      await tester.ensureVisible(removeButton);
      await tester.tap(removeButton);
      await tester.pump();
      expect(find.text('Upload Image'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Edit Category'), findsNothing);
      expect(find.byType(ShoeImage), findsNothing);
      expect(find.text(_original.icon), findsOneWidget);
      expect(firestore.document['imageUrl'], '');
      expect(firestore.document['imagePublicId'], '');
      expect(events, ['save', 'delete', 'load']);

      await provider.load(activeOnly: false);
      await tester.pump();
      expect(find.byType(ShoeImage), findsNothing);
      expect(find.text(_original.icon), findsOneWidget);
      expect(find.text(_original.name), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
