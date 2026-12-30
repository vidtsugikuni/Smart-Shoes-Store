import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/widgets/empty_state.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/shoe_image.dart';

/// Dedicated Admin Inventory Management screen with stock KPIs, low-stock filters,
/// quick restock (+5 / +10), and exact stock adjustment dialog synced with Firestore.
class AdminInventoryScreen extends StatefulWidget {
  const AdminInventoryScreen({super.key});

  @override
  State<AdminInventoryScreen> createState() => _AdminInventoryScreenState();
}

class _AdminInventoryScreenState extends State<AdminInventoryScreen> {
  String _search = '';
  String _filter = 'All';

  Future<void> _showAdjustStockDialog(ShoeProduct product) async {
    final controller = TextEditingController(text: '${product.stock}');
    final saved = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update Stock — ${product.name}'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'New Stock Quantity (pairs)',
            prefixIcon: Icon(Icons.inventory_2_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final qty = int.tryParse(controller.text.trim());
              if (qty != null && qty >= 0) {
                Navigator.pop(ctx, qty);
              }
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
            child: const Text('Save Stock'),
          ),
        ],
      ),
    );

    if (saved != null && mounted) {
      final provider = context.read<ProductProvider>();
      final updated = product.copyWith(stock: saved);
      final idx = provider.products.indexWhere((p) => p.id == product.id);
      if (idx != -1) {
        provider.products[idx] = updated;
      }
      await provider.save(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${product.name} stock updated to $saved pairs.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final all = provider.products.where((p) => p.active).toList();
    final totalUnits = all.fold<int>(0, (s, p) => s + p.stock);
    final lowStockCount = all.where((p) => p.stock > 0 && p.stock <= 10).length;
    final outOfStockCount = all.where((p) => p.stock <= 0).length;

    final filtered = all.where((p) {
      final q = _search.trim().toLowerCase();
      final matchesText = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q);
      final matchesFilter = switch (_filter) {
        'Low Stock' => p.stock > 0 && p.stock <= 10,
        'Out of Stock' => p.stock <= 0,
        'Healthy' => p.stock > 10,
        _ => true,
      };
      return matchesText && matchesFilter;
    }).toList()
      ..sort((a, b) => a.stock.compareTo(b.stock));

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Inventory Management',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink(context),
                        ),
                      ),
                      Text(
                        'Monitor real-time stock quantities, prevent overselling, and restock low inventory.',
                        style: TextStyle(color: AppColors.muted(context)),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => provider.load(activeOnly: false),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _kpi('Active SKUs', '${all.length}', Icons.inventory_2_outlined,
                    AppColors.primary),
                _kpi('Total Pairs', '$totalUnits', Icons.warehouse_outlined,
                    AppColors.info),
                _kpi('Low Stock (≤10)', '$lowStockCount',
                    Icons.warning_amber_rounded, AppColors.warning),
                _kpi('Out of Stock', '$outOfStockCount',
                    Icons.remove_shopping_cart_outlined, AppColors.error),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                hintText: 'Search sneaker or brand...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children:
                  ['All', 'Low Stock', 'Out of Stock', 'Healthy'].map((f) {
                final selected = f == _filter;
                return ChoiceChip(
                  label: Text(
                    f,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = f),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'No Matching Inventory Items',
                      subtitle: 'Adjust filters or add products in Products.',
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final p = filtered[i];
                        final badgeColor = p.stock <= 0
                            ? AppColors.error
                            : (p.stock <= 10
                                ? AppColors.warning
                                : AppColors.success);
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: ShoeImage(
                                    imageUrl: p.images.isNotEmpty
                                        ? p.images.first
                                        : '',
                                    borderRadius: 12,
                                    fallbackIconSize: 24,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        '${p.brand} • ${Formatters.currency(p.price)} • Sizes: ${p.sizes.join(', ')}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.muted(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${p.stock} pairs',
                                    style: TextStyle(
                                      color: badgeColor,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: () =>
                                      provider.restockProduct(p, 5),
                                  child: const Text('+5'),
                                ),
                                const SizedBox(width: 6),
                                FilledButton.tonal(
                                  onPressed: () =>
                                      provider.restockProduct(p, 10),
                                  child: const Text('+10'),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  tooltip: 'Set exact stock',
                                  onPressed: () => _showAdjustStockDialog(p),
                                  icon: const Icon(Icons.edit_outlined),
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

  Widget _kpi(String label, String value, IconData icon, Color color) {
    return SizedBox(
      width: 175,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.14),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
