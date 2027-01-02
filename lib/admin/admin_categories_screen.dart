import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/widgets/empty_state.dart';
import '../models/category.dart';
import '../providers/category_provider.dart';
import '../providers/product_provider.dart';
import '../services/storage_service.dart';
import '../utils/validators.dart';
import '../widgets/shoe_image.dart';

/// Admin Category Management screen supporting full CRUD for Sneakers, Running, Basketball, Casual, and Sports.
class AdminCategoriesScreen extends StatelessWidget {
  const AdminCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final categoryProvider = context.watch<CategoryProvider>();
    final productProvider = context.watch<ProductProvider>();
    final categories = categoryProvider.categories;

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Category Management',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink(context),
                      ),
                    ),
                    Text(
                      'Create, edit, or toggle store footwear categories.',
                      style: TextStyle(color: AppColors.muted(context)),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => _showCategoryDialog(context),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(175, 48),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Category'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: categoryProvider.loading
                  ? const Center(child: CircularProgressIndicator())
                  : categories.isEmpty
                      ? EmptyState(
                          icon: Icons.category_outlined,
                          title: 'No Categories Yet',
                          subtitle:
                              'Create Sneakers, Running, Basketball, Casual, or Sports categories.',
                          actionLabel: 'Add Category',
                          onAction: () => _showCategoryDialog(context),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = constraints.maxWidth >= 960
                                ? 3
                                : constraints.maxWidth >= 600
                                    ? 2
                                    : 1;
                            return GridView.builder(
                              itemCount: categories.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                childAspectRatio: cols == 1 ? 2.6 : 1.9,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                              ),
                              itemBuilder: (_, index) {
                                final cat = categories[index];
                                final count =
                                    productProvider.countForCategory(cat.id);
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 48,
                                              height: 48,
                                              decoration: BoxDecoration(
                                                color: AppColors.tint(context),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              child: cat.imageUrl.isNotEmpty
                                                  ? ShoeImage(
                                                      imageUrl: cat.imageUrl,
                                                      borderRadius: 14,
                                                      fallbackIconSize: 22,
                                                    )
                                                  : Center(
                                                      child: Text(
                                                        cat.icon,
                                                        style: const TextStyle(
                                                          fontSize: 24,
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    cat.name,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  Text(
                                                    '$count products • ${cat.active ? 'Active' : 'Hidden'}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: cat.active
                                                          ? AppColors.muted(
                                                              context)
                                                          : AppColors.error,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: categoryProvider.isDeleting(cat.id)
                                                  ? null : () => _showCategoryDialog(
                                                context,
                                                category: cat,
                                              ),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: categoryProvider.isDeleting(cat.id)
                                                  ? null : () => _confirmDelete(
                                                context,
                                                cat,
                                              ),
                                              tooltip: 'Delete category',
                                              icon: categoryProvider.isDeleting(cat.id)
                                                  ? const SizedBox(width: 20, height: 20,
                                                      child: CircularProgressIndicator(strokeWidth: 2))
                                                  : const Icon(
                                                      Icons.delete_outline_rounded,
                                                      color: AppColors.error,
                                                    ),
                                            ),
                                          ],
                                        ),
                                        if (cat.description.isNotEmpty)
                                          Text(
                                            cat.description,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ShoeCategory category,
  ) async {
    final products = context.read<ProductProvider>().countForCategory(category.id);
    if (products > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Move or delete the $products active product(s) in "${category.name}" first.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category'),
        content: Text('Permanently delete the empty category "${category.name}"? No products will be deleted.'),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(100, 42),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final cleaned = await context.read<CategoryProvider>().delete(category.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(cleaned
                ? '${category.name} deleted.'
                : '${category.name} deleted, but its image cleanup could not finish.')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete category: $e')),
          );
        }
      }
    }
  }

  Future<void> _showCategoryDialog(
    BuildContext context, {
    ShoeCategory? category,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: category?.name ?? '');
    final descCtrl = TextEditingController(text: category?.description ?? '');
    final orderCtrl =
        TextEditingController(text: '${category?.sortOrder ?? 1}');
    String selectedIcon = category?.icon ?? '👟';
    String existingImageUrl = category?.imageUrl ?? '';
    bool removeExistingImage = false;
    XFile? pickedFile;
    Uint8List? pickedPreview;
    bool saving = false;
    double uploadProgress = 0.0;
    String? uploadError;
    bool active = category?.active ?? true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(category == null ? 'Add Category' : 'Edit Category'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: nameCtrl,
                      validator: (v) =>
                          Validators.requiredField(v, label: 'Category Name'),
                      decoration:
                          const InputDecoration(labelText: 'Category Name'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: orderCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Sort Order'),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Category Image (Optional, JPG/PNG/WebP ≤ 5 MB)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (pickedPreview != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              pickedPreview!,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          )
                        else if (existingImageUrl.isNotEmpty &&
                            !removeExistingImage)
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: ShoeImage(
                              imageUrl: existingImageUrl,
                              borderRadius: 12,
                              fallbackIconSize: 22,
                            ),
                          ),
                        if (pickedPreview != null ||
                            (existingImageUrl.isNotEmpty &&
                                !removeExistingImage))
                          const SizedBox(width: 10),
                        OutlinedButton.icon(
                          // The global outlined-button theme fills its parent.
                          // Inside this Row, use a finite minimum width.
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  final picker = ImagePicker();
                                  final file = await picker.pickImage(
                                    source: ImageSource.gallery,
                                  );
                                  if (file == null) return;
                                  try {
                                    final bytes = await file.readAsBytes();
                                    StorageService.validateImageFile(
                                      fileName: file.name,
                                      byteLength: bytes.lengthInBytes,
                                      mimeType: file.mimeType,
                                    );
                                    setModalState(() {
                                      pickedFile = file;
                                      pickedPreview = bytes;
                                      removeExistingImage = false;
                                      uploadError = null;
                                    });
                                  } catch (e) {
                                    setModalState(
                                      () => uploadError = e.toString(),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: Text(
                            (pickedFile != null ||
                                    (existingImageUrl.isNotEmpty &&
                                        !removeExistingImage))
                                ? 'Replace Image'
                                : 'Upload Image',
                          ),
                        ),
                        if (pickedFile != null ||
                            (existingImageUrl.isNotEmpty &&
                                !removeExistingImage)) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Remove image',
                            onPressed: saving
                                ? null
                                : () => setModalState(() {
                                      pickedFile = null;
                                      pickedPreview = null;
                                      removeExistingImage = true;
                                    }),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (uploadError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        uploadError!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (saving && pickedFile != null) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: uploadProgress > 0 ? uploadProgress : null,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Uploading category image... ${(uploadProgress * 100).round()}%',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.muted(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'Fallback Icon',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: AppConstants.categoryIcons.map((icon) {
                        final selected = icon == selectedIcon;
                        return ChoiceChip(
                          label:
                              Text(icon, style: const TextStyle(fontSize: 18)),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setModalState(() => selectedIcon = icon),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active in Storefront'),
                      value: active,
                      onChanged: (v) => setModalState(() => active = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setModalState(() {
                        saving = true;
                        uploadError = null;
                      });
                      try {
                        final model = ShoeCategory(
                          id: category?.id ?? '',
                          name: nameCtrl.text.trim(),
                          icon: selectedIcon,
                          imageUrl: existingImageUrl,
                          imagePublicId: category?.imagePublicId ?? '',
                          description: descCtrl.text.trim(),
                          sortOrder: int.tryParse(orderCtrl.text.trim()) ?? 1,
                          active: active,
                        );
                        await context.read<CategoryProvider>().save(
                          model,
                          newImageFile: pickedFile,
                          removeExistingImage: removeExistingImage,
                          onUploadProgress: (progress) {
                            if (ctx.mounted) {
                              setModalState(() => uploadProgress = progress);
                            }
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (ctx.mounted) {
                          setModalState(() {
                            saving = false;
                            uploadError = e.toString();
                          });
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
