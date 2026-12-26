import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/empty_state.dart';
import '../../providers/category_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/shoe_image.dart';
import 'product_listing_screen.dart';

/// Displays shoe categories (Sneakers, Running, Basketball, Sports, Casual) with icons and product counts.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final categoryProvider = context.watch<CategoryProvider>();
    final productProvider = context.watch<ProductProvider>();
    final categories = categoryProvider.activeCategories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
      ),
      body: categoryProvider.loading
          ? const Center(child: CircularProgressIndicator())
          : categories.isEmpty
              ? EmptyState(
                  icon: Icons.category_outlined,
                  title: 'No Categories Found',
                  subtitle:
                      'Load the starter shoe categories to browse Sneakers, Running, Basketball, Sports, and Casual.',
                  actionLabel: 'Load Demo Categories',
                  onAction: () {
                    categoryProvider.loadDemoCategories();
                    productProvider.loadDemoProducts();
                  },
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 850
                        ? 3
                        : constraints.maxWidth >= 520
                            ? 2
                            : 1;
                    return GridView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: categories.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        childAspectRatio: cols == 1 ? 3.0 : 1.7,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemBuilder: (_, index) {
                        final cat = categories[index];
                        final count = productProvider.countForCategory(cat.id);

                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              productProvider.setCategory(cat.id);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ProductListingScreen(
                                    initialCategoryId: cat.id,
                                    title: cat.name,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Row(
                                children: [
                                  Container(
                                    width: 62,
                                    height: 62,
                                    decoration: BoxDecoration(
                                      gradient:
                                          AppColors.softBgGradient(context),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: AppColors.outline(context),
                                      ),
                                    ),
                                    child: cat.imageUrl.isNotEmpty
                                        ? ShoeImage(
                                            imageUrl: cat.imageUrl,
                                            borderRadius: 17,
                                            fallbackIconSize: 28,
                                          )
                                        : Center(
                                            child: Text(
                                              cat.icon,
                                              style:
                                                  const TextStyle(fontSize: 30),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          cat.name,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ink(context),
                                          ),
                                        ),
                                        if (cat.description.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            cat.description,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.muted(context),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.tint(context),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '$count ${count == 1 ? 'Product' : 'Products'}',
                                            style: const TextStyle(
                                              color: AppColors.primary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 16,
                                    color: AppColors.muted(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
