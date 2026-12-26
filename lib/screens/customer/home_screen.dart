import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/payment_methods.dart';
import '../../core/widgets/section_header.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/banner_slider.dart';
import '../../widgets/product_card.dart';
import '../../widgets/theme_toggle_button.dart';
import 'product_detail_screen.dart';
import 'product_listing_screen.dart';

/// Customer Home Screen featuring Search Bar, Banner Slider, Categories, New Arrivals, Popular, and Featured Products.
class HomeScreen extends StatelessWidget {
  final VoidCallback? onOpenCategoriesTab;

  const HomeScreen({super.key, this.onOpenCategoriesTab});

  void _openListing(
    BuildContext context, {
    String? categoryId,
    String? brand,
    String? title,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductListingScreen(
          initialCategoryId: categoryId,
          initialBrand: brand,
          title: title ?? 'Shop Shoes',
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, ShoeProduct product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(product: product),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final productProvider = context.watch<ProductProvider>();
    final categoryProvider = context.watch<CategoryProvider>();

    final categories = categoryProvider.activeCategories;
    final newArrivals = productProvider.newArrivals;
    final popular = productProvider.popularProducts;
    final featured = productProvider.featuredProducts;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          productProvider.load(),
          categoryProvider.load(),
        ]);
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const AppLogo(size: 44, borderRadius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SMART SHOE STORE',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          auth.profile != null
                              ? 'Hi, ${auth.profile!.name.split(' ').first} 👋'
                              : AppConstants.tagline,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const ThemeToggleButton(tonal: true),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () => _openListing(context),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.tint(context),
                      foregroundColor: AppColors.primary,
                    ),
                    icon: const Icon(Icons.search_rounded),
                  ),
                ],
              ),
            ),
          ),

          // Search Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: TextField(
                readOnly: true,
                onTap: () => _openListing(context),
                decoration: InputDecoration(
                  hintText: 'Search Nike, Running, Sneakers...',
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: AppColors.primary),
                  suffixIcon:
                      Icon(Icons.tune_rounded, color: AppColors.muted(context)),
                ),
              ),
            ),
          ),

          // Image Banner Slider
          SliverToBoxAdapter(
            child: BannerSlider(
              onExploreCategory: (catId) =>
                  _openListing(context, categoryId: catId),
            ),
          ),

          // Accepted Payment Strip (ABA, ACLEDA, Cash On Delivery)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.card(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outline(context)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_2_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Accepted Payments:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink(context),
                          ),
                        ),
                      ],
                    ),
                    ...PaymentMethods.all.map(
                      (m) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: m.primaryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          m.shortCode == 'COD'
                              ? 'Cash On Delivery'
                              : '${m.shortCode} KHQR',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: m.primaryColor == AppColors.primary
                                ? (AppColors.isDark(context)
                                    ? AppColors.secondary
                                    : AppColors.primary)
                                : (AppColors.isDark(context)
                                    ? Colors.white
                                    : m.primaryColor),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Demo loader prompt if Firestore is empty
          if (!productProvider.loading && productProvider.products.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Card(
                  color: AppColors.tint(context),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Catalog is currently empty',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.ink(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Load the sample shoe collection to preview the storefront immediately, or add products from the Admin Dashboard.',
                          style: TextStyle(
                            color: AppColors.muted(context),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            categoryProvider.loadDemoCategories();
                            productProvider.loadDemoProducts();
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(200, 44),
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: const Text('Load Demo Catalog'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Categories Section
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),
                SectionHeader(
                  title: 'Categories',
                  actionText: 'See All',
                  onAction: onOpenCategoriesTab ?? () => _openListing(context),
                ),
                SizedBox(
                  height: 92,
                  child: categories.isEmpty
                      ? Center(
                          child: Text(
                            'No categories loaded yet',
                            style: TextStyle(color: AppColors.muted(context)),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: categories.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, index) {
                            final cat = categories[index];
                            final count =
                                productProvider.countForCategory(cat.id);
                            return InkWell(
                              onTap: () => _openListing(
                                context,
                                categoryId: cat.id,
                                title: cat.name,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: 108,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.card(context),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.outline(context),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(cat.icon,
                                        style: const TextStyle(fontSize: 24)),
                                    const SizedBox(height: 4),
                                    Text(
                                      cat.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: AppColors.ink(context),
                                      ),
                                    ),
                                    Text(
                                      '$count items',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AppColors.muted(context),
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

          // Shop by Brand Strip
          if (productProvider.brands.isNotEmpty)
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Shop by Brand'),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: productProvider.brands.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final brand = productProvider.brands[index];
                        return ActionChip(
                          avatar: const Icon(
                            Icons.verified_outlined,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          label: Text(
                            brand,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onPressed: () => _openListing(
                            context,
                            brand: brand,
                            title: brand,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

          if (productProvider.loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else ...[
            // New Arrival Shoes
            if (newArrivals.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'New Arrival Shoes',
                      actionText: 'View All',
                      onAction: () =>
                          _openListing(context, title: 'New Arrivals'),
                    ),
                    SizedBox(
                      height: 256,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: newArrivals.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, index) {
                          final product = newArrivals[index];
                          return SizedBox(
                            width: 174,
                            child: ProductCard(
                              product: product,
                              onTap: () => _openDetail(context, product),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Popular Products
            if (popular.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'Popular Products',
                      actionText: 'View All',
                      onAction: () =>
                          _openListing(context, title: 'Popular Shoes'),
                    ),
                    SizedBox(
                      height: 256,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: popular.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, index) {
                          final product = popular[index];
                          return SizedBox(
                            width: 174,
                            child: ProductCard(
                              product: product,
                              onTap: () => _openDetail(context, product),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Featured Products Grid
            if (featured.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: SectionHeader(
                    title: 'Featured Products',
                    actionText: 'Explore Store',
                    onAction: () => _openListing(context),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.crossAxisExtent >= 900
                        ? 4
                        : constraints.crossAxisExtent >= 600
                            ? 3
                            : 2;
                    return SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (_, index) {
                          final product = featured[index];
                          return ProductCard(
                            product: product,
                            onTap: () => _openDetail(context, product),
                          );
                        },
                        childCount: featured.length,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        childAspectRatio: 0.68,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
