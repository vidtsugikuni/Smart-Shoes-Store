import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/widgets/empty_state.dart';
import '../models/product.dart';
import '../providers/category_provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/shoe_image.dart';

/// Admin Product Management screen supporting Add, Edit, Delete, multiple Firebase Storage images, sizes, colors, and stock.
class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final categories = context.watch<CategoryProvider>().categories;

    final filtered = productProvider.products.where((p) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q);
    }).toList();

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
                      'Product Management',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink(context),
                      ),
                    ),
                    Text(
                      'Add, edit, or remove shoes and manage Firebase Storage photos.',
                      style: TextStyle(color: AppColors.muted(context)),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => _openProductDialog(context),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(170, 48),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Product'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search inventory by shoe name or brand...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: productProvider.loading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No Products Found',
                          subtitle:
                              'Add your first shoe product or seed sample data in Settings.',
                          actionLabel: 'Add Product',
                          onAction: () => _openProductDialog(context),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) {
                            final p = filtered[index];
                            final catName = categories
                                    .where((c) => c.id == p.categoryId)
                                    .map((c) => c.name)
                                    .firstOrNull ??
                                p.categoryId;

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 72,
                                      height: 72,
                                      child: ShoeImage(
                                        imageUrl: p.images.isNotEmpty
                                            ? p.images.first
                                            : '',
                                        borderRadius: 14,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${p.brand} • $catName • ${Formatters.currency(p.price)}',
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 8,
                                            children: [
                                              _tagChip(
                                                'Stock: ${p.stock}',
                                                p.stock > 0
                                                    ? AppColors.success
                                                    : AppColors.error,
                                              ),
                                              _tagChip(
                                                '${p.images.length} photos',
                                                AppColors.primary,
                                              ),
                                              if (p.featured)
                                                _tagChip(
                                                  'Featured',
                                                  AppColors.secondary,
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => _openProductDialog(
                                        context,
                                        product: p,
                                      ),
                                      tooltip: 'Edit product',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => _confirmDelete(p),
                                      tooltip: 'Delete product',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tagChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ShoeProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Remove "${product.name}" from the catalog?'),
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

    if (confirmed == true && mounted) {
      await context.read<ProductProvider>().delete(product.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${product.name} deleted.')),
        );
      }
    }
  }

  Future<void> _openProductDialog(
    BuildContext context, {
    ShoeProduct? product,
  }) async {
    final formKey = GlobalKey<FormState>();
    final categories = context.read<CategoryProvider>().categories;
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final brandCtrl = TextEditingController(text: product?.brand ?? '');
    final descCtrl = TextEditingController(text: product?.description ?? '');
    final priceCtrl = TextEditingController(
      text: product != null ? product.price.toStringAsFixed(2) : '',
    );
    final stockCtrl = TextEditingController(
      text: product != null ? '${product.stock}' : '20',
    );
    final imageUrlCtrl = TextEditingController();

    String selectedCategory = product?.categoryId.isNotEmpty == true
        ? product!.categoryId
        : (categories.isNotEmpty ? categories.first.id : 'sneakers');

    final existingUrls = List<String>.from(product?.images ?? const []);
    final pickedFiles = <XFile>[];
    final selectedSizes = Set<String>.from(
      product?.sizes.isNotEmpty == true ? product!.sizes : ['39', '40', '41', '42'],
    );
    final selectedColors = Set<String>.from(
      product?.colors.isNotEmpty == true ? product!.colors : ['Black', 'White'],
    );
    bool isNewArrival = product?.isNewArrival ?? true;
    bool isPopular = product?.isPopular ?? false;
    bool featured = product?.featured ?? false;
    bool saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(product == null ? 'Add New Product' : 'Edit Product'),
          content: SizedBox(
            width: 560,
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
                          Validators.requiredField(v, label: 'Product Name'),
                      decoration:
                          const InputDecoration(labelText: 'Product Name'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: brandCtrl,
                            validator: (v) =>
                                Validators.requiredField(v, label: 'Brand'),
                            decoration:
                                const InputDecoration(labelText: 'Brand'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: categories.any((c) => c.id == selectedCategory)
                                ? selectedCategory
                                : null,
                            decoration:
                                const InputDecoration(labelText: 'Category'),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text('${c.icon} ${c.name}'),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selectedCategory = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) =>
                                Validators.positiveNumber(v, label: 'Price'),
                            decoration:
                                const InputDecoration(labelText: 'Price (\$)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) => Validators.nonNegativeInt(
                              v,
                              label: 'Stock Quantity',
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Stock Quantity',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 3,
                      validator: (v) =>
                          Validators.requiredField(v, label: 'Description'),
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Multiple Images Section
                    const Text(
                      'Product Images (Upload to Firebase Storage or add URL)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final files = await picker.pickMultiImage();
                            if (files.isNotEmpty) {
                              setModalState(() => pickedFiles.addAll(files));
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(180, 42),
                          ),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('Pick Images'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: imageUrlCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Or paste image URL (https://...)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            final url = imageUrlCtrl.text.trim();
                            if (url.isNotEmpty) {
                              setModalState(() {
                                existingUrls.add(url);
                                imageUrlCtrl.clear();
                              });
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(80, 48),
                          ),
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    if (existingUrls.isNotEmpty || pickedFiles.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...existingUrls.map(
                            (url) => Chip(
                              avatar: SizedBox(
                                width: 22,
                                height: 22,
                                child: ShoeImage(
                                  imageUrl: url,
                                  borderRadius: 6,
                                  fallbackIconSize: 12,
                                ),
                              ),
                              label: Text(
                                url.length > 22
                                    ? '${url.substring(0, 22)}...'
                                    : url,
                              ),
                              onDeleted: () => setModalState(
                                () => existingUrls.remove(url),
                              ),
                            ),
                          ),
                          ...pickedFiles.map(
                            (file) => Chip(
                              avatar: const Icon(Icons.image, size: 16),
                              label: Text(file.name),
                              onDeleted: () => setModalState(
                                () => pickedFiles.remove(file),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Available Sizes
                    const Text(
                      'Available Sizes',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppConstants.defaultSizes.map((s) {
                        final selected = selectedSizes.contains(s);
                        return FilterChip(
                          label: Text(
                            s,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppColors.ink(context),
                            ),
                          ),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (v) => setModalState(() {
                            if (v) {
                              selectedSizes.add(s);
                            } else {
                              selectedSizes.remove(s);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Available Colors
                    const Text(
                      'Available Colors',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppConstants.defaultColors.map((c) {
                        final selected = selectedColors.contains(c);
                        return FilterChip(
                          label: Text(
                            c,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppColors.ink(context),
                            ),
                          ),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: (v) => setModalState(() {
                            if (v) {
                              selectedColors.add(c);
                            } else {
                              selectedColors.remove(c);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('New Arrival'),
                      value: isNewArrival,
                      onChanged: (v) =>
                          setModalState(() => isNewArrival = v ?? false),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Popular Product'),
                      value: isPopular,
                      onChanged: (v) =>
                          setModalState(() => isPopular = v ?? false),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Featured Product'),
                      value: featured,
                      onChanged: (v) =>
                          setModalState(() => featured = v ?? false),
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
                      setModalState(() => saving = true);
                      try {
                        final model = ShoeProduct(
                          id: product?.id ?? '',
                          name: nameCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          brand: brandCtrl.text.trim(),
                          categoryId: selectedCategory,
                          price: double.parse(priceCtrl.text.trim()),
                          originalPrice: product?.originalPrice,
                          images: existingUrls,
                          sizes: selectedSizes.isEmpty
                              ? ['40', '41']
                              : selectedSizes.toList(),
                          colors: selectedColors.isEmpty
                              ? ['Black']
                              : selectedColors.toList(),
                          stock: int.parse(stockCtrl.text.trim()),
                          rating: product?.rating ?? 4.7,
                          reviewCount: product?.reviewCount ?? 0,
                          reviews: product?.reviews ?? const [],
                          isNewArrival: isNewArrival,
                          isPopular: isPopular,
                          featured: featured,
                          active: true,
                          createdAt: product?.createdAt,
                        );
                        await context.read<ProductProvider>().save(
                              model,
                              newImageFiles: pickedFiles,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
              child: Text(saving ? 'Saving...' : 'Save Product'),
            ),
          ],
        ),
      ),
    );
  }
}
