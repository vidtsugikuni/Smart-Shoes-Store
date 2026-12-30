import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/empty_state.dart';
import '../../providers/category_provider.dart';
import '../../providers/product_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/product_card.dart';
import 'product_detail_screen.dart';

/// Product Listing Screen with Search Shoes, Filter by Category, Filter by Price, and Grid View.
class ProductListingScreen extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialBrand;
  final String title;

  const ProductListingScreen({
    super.key,
    this.initialCategoryId,
    this.initialBrand,
    this.title = 'Shop All Shoes',
  });

  @override
  State<ProductListingScreen> createState() => _ProductListingScreenState();
}

class _ProductListingScreenState extends State<ProductListingScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final products = context.read<ProductProvider>();
    _searchController = TextEditingController(text: products.search);
    if (widget.initialCategoryId != null || widget.initialBrand != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = context.read<ProductProvider>();
        if (widget.initialCategoryId != null) {
          provider.setCategory(widget.initialCategoryId!);
        }
        if (widget.initialBrand != null) {
          provider.setBrand(widget.initialBrand!);
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openPriceFilterSheet() async {
    final provider = context.read<ProductProvider>();
    final maxAllowed = provider.maxCatalogPrice;
    RangeValues range = RangeValues(
      provider.minPrice ?? 0,
      (provider.maxPrice ?? maxAllowed).clamp(0, maxAllowed),
    );
    ProductSort sort = provider.sortBy;
    String selectedSize = provider.sizeFilter;
    String selectedColor = provider.colorFilter;
    bool inStockOnly = provider.inStockOnly;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      'Filter & Sort',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        provider.clearFilters();
                        _searchController.clear();
                        Navigator.pop(ctx);
                      },
                      child: const Text('Reset All'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Price Range: ${Formatters.currency(range.start)} - ${Formatters.currency(range.end)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                RangeSlider(
                  values: range,
                  min: 0,
                  max: maxAllowed,
                  divisions: 20,
                  activeColor: AppColors.primary,
                  labels: RangeLabels(
                    Formatters.currency(range.start),
                    Formatters.currency(range.end),
                  ),
                  onChanged: (values) => setModalState(() => range = values),
                ),
                const SizedBox(height: 8),
                const Text(
                  'EU Size',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: AppConstants.defaultSizes.map((s) {
                    final active = selectedSize == s;
                    return ChoiceChip(
                      label: Text(
                        s,
                        style: TextStyle(
                          fontSize: 12,
                          color: active ? Colors.white : AppColors.ink(context),
                        ),
                      ),
                      selected: active,
                      showCheckmark: false,
                      onSelected: (_) => setModalState(
                        () => selectedSize = active ? '' : s,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Color',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: AppConstants.defaultColors.map((c) {
                    final active = selectedColor == c;
                    return ChoiceChip(
                      label: Text(
                        c,
                        style: TextStyle(
                          fontSize: 12,
                          color: active ? Colors.white : AppColors.ink(context),
                        ),
                      ),
                      selected: active,
                      showCheckmark: false,
                      onSelected: (_) => setModalState(
                        () => selectedColor = active ? '' : c,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('In Stock Only'),
                  value: inStockOnly,
                  onChanged: (v) => setModalState(() => inStockOnly = v),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sort By',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _sortChip(
                      'Featured',
                      ProductSort.featured,
                      sort,
                      (s) => setModalState(() => sort = s),
                    ),
                    _sortChip(
                      'Price: Low to High',
                      ProductSort.priceLowToHigh,
                      sort,
                      (s) => setModalState(() => sort = s),
                    ),
                    _sortChip(
                      'Price: High to Low',
                      ProductSort.priceHighToLow,
                      sort,
                      (s) => setModalState(() => sort = s),
                    ),
                    _sortChip(
                      'Top Rated',
                      ProductSort.topRated,
                      sort,
                      (s) => setModalState(() => sort = s),
                    ),
                    _sortChip(
                      'Newest',
                      ProductSort.newest,
                      sort,
                      (s) => setModalState(() => sort = s),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: () {
                    provider.setPriceRange(
                      range.start <= 0 ? null : range.start,
                      range.end >= maxAllowed ? null : range.end,
                    );
                    provider.setSizeFilter(selectedSize);
                    provider.setColorFilter(selectedColor);
                    provider.setInStockOnly(inStockOnly);
                    provider.setSortBy(sort);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Apply Filters'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sortChip(
    String label,
    ProductSort value,
    ProductSort current,
    ValueChanged<ProductSort> onSelect,
  ) {
    final selected = value == current;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : AppColors.ink(context),
          fontWeight: FontWeight.w600,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelect(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final categories = context.watch<CategoryProvider>().activeCategories;
    final items = productProvider.filtered;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            onPressed: _openPriceFilterSheet,
            tooltip: 'Filter by price & sort',
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: productProvider.setSearch,
                    decoration: InputDecoration(
                      hintText: 'Search sneakers, brands...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                productProvider.setSearch('');
                              },
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _openPriceFilterSheet,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.tune_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      'All',
                      style: TextStyle(
                        color: productProvider.categoryId.isEmpty
                            ? Colors.white
                            : AppColors.ink(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: productProvider.categoryId.isEmpty,
                    showCheckmark: false,
                    onSelected: (_) => productProvider.setCategory(''),
                  ),
                ),
                ...categories.map((cat) {
                  final selected = productProvider.categoryId == cat.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        '${cat.icon} ${cat.name}',
                        style: TextStyle(
                          color:
                              selected ? Colors.white : AppColors.ink(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => productProvider.setCategory(
                        selected ? '' : cat.id,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          if (productProvider.brands.isNotEmpty) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: productProvider.brands.map((brand) {
                  final selected = productProvider.brand.toLowerCase() ==
                      brand.toLowerCase();
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(
                        brand,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color:
                              selected ? Colors.white : AppColors.ink(context),
                        ),
                      ),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => productProvider.setBrand(
                        selected ? '' : brand,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No Matching Shoes',
                    subtitle:
                        'Try adjusting your search keywords, category, or price filter.',
                    actionLabel: 'Clear Filters',
                    onAction: () {
                      _searchController.clear();
                      productProvider.clearFilters();
                    },
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 900
                          ? 4
                          : constraints.maxWidth >= 600
                              ? 3
                              : 2;
                      return GridView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          childAspectRatio: 0.67,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemBuilder: (_, index) {
                          final product = items[index];
                          return ProductCard(
                            product: product,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProductDetailScreen(product: product),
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
    );
  }
}
