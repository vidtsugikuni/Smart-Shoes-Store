import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/gradient_button.dart';
import '../../models/cart_item.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shoe_image.dart';
import 'checkout_screen.dart';

/// Displays full shoe details: image gallery, description, brand, sizes, colors, stock, reviews, Add to Cart & Buy Now.
class ProductDetailScreen extends StatefulWidget {
  final ShoeProduct product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final PageController _galleryController = PageController();
  int _imageIndex = 0;
  int _quantity = 1;
  late String _selectedSize;
  late String _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedSize =
        widget.product.sizes.isNotEmpty ? widget.product.sizes.first : '40';
    _selectedColor = widget.product.colors.isNotEmpty
        ? widget.product.colors.first
        : 'Black';
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  Color _mapColorSwatch(String name) {
    switch (name.toLowerCase()) {
      case 'purple':
        return AppColors.primary;
      case 'black':
        return const Color(0xFF1E1E24);
      case 'white':
        return const Color(0xFFF5F5F7);
      case 'red':
        return const Color(0xFFEF4444);
      case 'blue':
        return const Color(0xFF3B82F6);
      case 'grey':
      case 'gray':
        return const Color(0xFF9CA3AF);
      case 'green':
        return const Color(0xFF10B981);
      case 'orange':
        return const Color(0xFFF97316);
      default:
        return AppColors.secondary;
    }
  }

  void _showSizeGuideDialog() {
    const rows = [
      ('37', '5', '4.5', '23.5 cm'),
      ('38', '6', '5', '24.0 cm'),
      ('39', '6.5', '5.5', '24.5 cm'),
      ('40', '7', '6', '25.0 cm'),
      ('41', '8', '7', '26.0 cm'),
      ('42', '8.5', '7.5', '26.5 cm'),
      ('43', '9.5', '8.5', '27.5 cm'),
      ('44', '10', '9', '28.0 cm'),
      ('45', '11', '10', '29.0 cm'),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Shoe Size Guide (EU / US / UK / CM)'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Table(
              border: TableBorder.all(
                color: AppColors.outline(context),
                borderRadius: BorderRadius.circular(8),
              ),
              children: [
                const TableRow(
                  children: [
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('EU',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('US',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('UK',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Foot',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                ...rows.map(
                  (r) => TableRow(
                    children: [
                      Padding(
                          padding: const EdgeInsets.all(8), child: Text(r.$1)),
                      Padding(
                          padding: const EdgeInsets.all(8), child: Text(r.$2)),
                      Padding(
                          padding: const EdgeInsets.all(8), child: Text(r.$3)),
                      Padding(
                          padding: const EdgeInsets.all(8), child: Text(r.$4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openImageZoom(String imageUrl) {
    if (imageUrl.trim().isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 3.5,
              child: AspectRatio(
                aspectRatio: 1,
                child: ShoeImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  borderRadius: 12,
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                onPressed: () => Navigator.pop(ctx),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addToCart(ShoeProduct current) {
    final added = context.read<CartProvider>().tryAdd(
          current,
          _selectedSize,
          _selectedColor,
          quantity: _quantity,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? '$_quantity x ${current.name} (Size $_selectedSize, $_selectedColor) added to cart'
              : 'Stock limit (${current.stock}) reached in your cart',
        ),
      ),
    );
  }

  void _buyNow(ShoeProduct current) {
    final qty = current.stock > 0 ? _quantity.clamp(1, current.stock) : 1;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          directItems: [
            CartItem(
              product: current,
              size: _selectedSize,
              color: _selectedColor,
              quantity: qty,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showWriteReviewDialog(ShoeProduct current) async {
    final auth = context.read<AuthProvider>();
    if (auth.profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to submit a review.')),
      );
      return;
    }

    double rating = 5.0;
    final commentController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Write a Review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Your Rating'),
              const SizedBox(height: 6),
              Row(
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    onPressed: () =>
                        setModalState(() => rating = star.toDouble()),
                    icon: Icon(
                      star <= rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 30,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Share your thoughts on fit & comfort',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );

    if (submitted == true &&
        commentController.text.trim().isNotEmpty &&
        mounted) {
      await context.read<ProductProvider>().addReview(
            product: current,
            userId: auth.profile!.id,
            userName: auth.profile!.name,
            rating: rating,
            comment: commentController.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thank you for your review!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsProvider = context.watch<ProductProvider>();
    final current =
        productsProvider.findById(widget.product.id) ?? widget.product;
    final auth = context.watch<AuthProvider>();
    final isFav = auth.isFavorite(current.id);
    final images = current.images.isNotEmpty ? current.images : [''];

    return Scaffold(
      appBar: AppBar(
        title: Text(current.brand),
        actions: [
          IconButton(
            onPressed: () {
              if (auth.profile == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sign in to save favorites.')),
                );
                return;
              }
              auth.toggleFavorite(current.id);
            },
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? AppColors.error : AppColors.ink(context),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              // Product Image Gallery
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    SizedBox(
                      height: 310,
                      child: Stack(
                        children: [
                          PageView.builder(
                            controller: _galleryController,
                            itemCount: images.length,
                            onPageChanged: (i) =>
                                setState(() => _imageIndex = i),
                            itemBuilder: (_, i) => GestureDetector(
                              onTap: () => _openImageZoom(images[i]),
                              child: ShoeImage(
                                imageUrl: images[i],
                                borderRadius: 24,
                                fallbackIconSize: 80,
                              ),
                            ),
                          ),
                          if (images[0].isNotEmpty)
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.zoom_in_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Tap to zoom',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (current.hasDiscount)
                            Positioned(
                              top: 14,
                              left: 14,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  gradient: AppColors.primaryGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'SAVE ${current.discountPercent}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (images.length > 1) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 62,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: images.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, i) {
                            final selected = i == _imageIndex;
                            return GestureDetector(
                              onTap: () => _galleryController.animateToPage(
                                i,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOut,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 62,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.border,
                                    width: selected ? 2.2 : 1,
                                  ),
                                ),
                                child: ShoeImage(
                                  imageUrl: images[i],
                                  borderRadius: 10,
                                  fallbackIconSize: 22,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Main Info Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceTint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                current.brand.toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              current.stock > 0
                                  ? Icons.check_circle_rounded
                                  : Icons.cancel_rounded,
                              size: 16,
                              color: current.stock > 0
                                  ? AppColors.success
                                  : AppColors.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              current.stock > 0
                                  ? '${current.stock} pairs in stock'
                                  : 'Out of stock',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: current.stock > 0
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          current.name,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              Formatters.currency(current.price),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            if (current.hasDiscount) ...[
                              const SizedBox(width: 10),
                              Text(
                                Formatters.currency(current.originalPrice!),
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: AppColors.textSecondary,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF8E6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.star_rounded,
                                      color: Color(0xFFF59E0B), size: 18),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${current.rating.toStringAsFixed(1)} (${current.reviewCount})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Description',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.ink(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          current.description,
                          style: TextStyle(
                            color: AppColors.muted(context),
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Size Selection
                        Row(
                          children: [
                            Text(
                              'Select Size (EU)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.ink(context),
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: _showSizeGuideDialog,
                              icon: const Icon(Icons.straighten_rounded,
                                  size: 16),
                              label: const Text('Size Guide'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: (current.sizes.isEmpty
                                  ? ['39', '40', '41', '42']
                                  : current.sizes)
                              .map((size) {
                            final selected = size == _selectedSize;
                            return ChoiceChip(
                              label: Text(
                                size,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.ink(context),
                                ),
                              ),
                              selected: selected,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _selectedSize = size),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),

                        // Color Selection
                        Text(
                          'Select Color',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.ink(context),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: (current.colors.isEmpty
                                  ? ['Black', 'White']
                                  : current.colors)
                              .map((colorName) {
                            final selected = colorName == _selectedColor;
                            return ChoiceChip(
                              avatar: CircleAvatar(
                                radius: 8,
                                backgroundColor: _mapColorSwatch(colorName),
                              ),
                              label: Text(
                                colorName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.ink(context),
                                ),
                              ),
                              selected: selected,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _selectedColor = colorName),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),

                        // Quantity Selection
                        Row(
                          children: [
                            Text(
                              'Quantity',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.ink(context),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.bg(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.outline(context),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: _quantity > 1
                                        ? () => setState(() => _quantity--)
                                        : null,
                                    icon: const Icon(Icons.remove, size: 18),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      '${current.stock == 0 ? 0 : _quantity.clamp(1, current.stock)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: current.stock > 0 &&
                                            _quantity < current.stock
                                        ? () => setState(() => _quantity++)
                                        : null,
                                    icon: const Icon(Icons.add, size: 18),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Reviews Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Customer Reviews (${current.reviews.length})',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: AppColors.ink(context),
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => _showWriteReviewDialog(current),
                              icon: const Icon(Icons.rate_review_outlined,
                                  size: 18),
                              label: const Text('Write Review'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (current.reviews.isEmpty)
                          Text(
                            'No reviews yet. Be the first to review this pair!',
                            style: TextStyle(color: AppColors.muted(context)),
                          )
                        else
                          ...current.reviews.map(
                            (r) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 14,
                                        backgroundColor:
                                            AppColors.tint(context),
                                        child: Text(
                                          r.userName.isNotEmpty
                                              ? r.userName[0].toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          r.userName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const Icon(Icons.star_rounded,
                                          size: 16, color: Color(0xFFF59E0B)),
                                      const SizedBox(width: 2),
                                      Text(
                                        r.rating.toStringAsFixed(1),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    r.comment,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const Divider(height: 18),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Builder(
                builder: (context) {
                  final related = productsProvider.relatedTo(current);
                  if (related.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'You Might Also Like',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 256,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: related.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, idx) {
                            final item = related[idx];
                            return SizedBox(
                              width: 174,
                              child: ProductCard(
                                product: item,
                                onTap: () =>
                                    Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ProductDetailScreen(product: item),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            border: Border(
              top: BorderSide(color: AppColors.outline(context)),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          current.stock > 0 ? () => _addToCart(current) : null,
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: Text(
                        current.stock > 0 ? 'Add to Cart' : 'Out of Stock',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GradientButton(
                      label: current.stock > 0 ? 'Buy Now' : 'Unavailable',
                      icon: Icons.flash_on_rounded,
                      onPressed:
                          current.stock > 0 ? () => _buyNow(current) : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
