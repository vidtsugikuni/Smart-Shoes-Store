import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/empty_state.dart';
import '../../localization/app_strings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/shoe_image.dart';
import 'product_detail_screen.dart';

/// Dedicated Customer Wishlist screen synchronized with Firestore user `favoriteIds`.
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final products = context.watch<ProductProvider>().products;
    final cart = context.read<CartProvider>();
    final favs =
        products.where((p) => auth.favoriteIds.contains(p.id)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${AppStrings.of(context, 'wishlist')} (${favs.length})'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: favs.isEmpty
              ? const EmptyState(
                  icon: Icons.favorite_border_rounded,
                  title: 'Your Wishlist Is Empty',
                  subtitle:
                      'Tap the heart icon on any sneaker to save it here for quick shopping later.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: favs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final shoe = favs[i];
                    final defaultSize =
                        shoe.sizes.isNotEmpty ? shoe.sizes.first : '40';
                    final defaultColor =
                        shoe.colors.isNotEmpty ? shoe.colors.first : 'Black';

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProductDetailScreen(product: shoe),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 78,
                                height: 78,
                                child: ShoeImage(
                                  imageUrl: shoe.images.isNotEmpty
                                      ? shoe.images.first
                                      : '',
                                  borderRadius: 14,
                                  fallbackIconSize: 32,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shoe.brand.toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    Text(
                                      shoe.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      Formatters.currency(shoe.price),
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        FilledButton.tonalIcon(
                                          onPressed: shoe.stock <= 0
                                              ? null
                                              : () {
                                                  final ok = cart.tryAdd(
                                                    shoe,
                                                    defaultSize,
                                                    defaultColor,
                                                  );
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        ok
                                                            ? '${shoe.name} added to cart.'
                                                            : 'Stock limit reached.',
                                                      ),
                                                    ),
                                                  );
                                                },
                                          icon: const Icon(
                                            Icons.add_shopping_cart_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            shoe.stock > 0
                                                ? 'Add to Cart'
                                                : 'Out of Stock',
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Remove from wishlist',
                                          onPressed: () =>
                                              auth.toggleFavorite(shoe.id),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
