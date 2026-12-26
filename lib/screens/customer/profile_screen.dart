import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/seed_service.dart';
import 'product_detail_screen.dart';

/// Customer Profile Screen with User Info, Order History link, Favorites, Settings, and Logout.
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onOpenOrdersTab;

  const ProfileScreen({super.key, this.onOpenOrdersTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notificationsEnabled = true;

  Future<void> _showEditProfileDialog() async {
    final auth = context.read<AuthProvider>();
    final profile = auth.profile;
    if (profile == null) return;

    final name = TextEditingController(text: profile.name);
    final phone = TextEditingController(text: profile.phone);
    final address = TextEditingController(text: profile.address);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: address,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Default Address'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      await auth.updateProfile(
        name: name.text,
        phone: phone.text,
        address: address.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
      }
    }
  }

  Future<void> _showFavoritesSheet() async {
    final auth = context.read<AuthProvider>();
    final products = context.read<ProductProvider>().products;
    final favs =
        products.where((p) => auth.favoriteIds.contains(p.id)).toList();

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saved Favorites (${favs.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (favs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('No favorite shoes saved yet.'),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: favs.length,
                  itemBuilder: (_, i) {
                    final shoe = favs[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.tint(context),
                        child:
                            const Icon(Icons.favorite, color: AppColors.error),
                      ),
                      title: Text(shoe.name),
                      subtitle: Text(
                          '${shoe.brand} • \$${shoe.price.toStringAsFixed(2)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProductDetailScreen(product: shoe),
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          if (profile != null)
            IconButton(
              onPressed: _showEditProfileDialog,
              tooltip: 'Edit Profile',
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: Colors.white,
                      child: Text(
                        (profile?.name.isNotEmpty ?? false)
                            ? profile!.name[0].toUpperCase()
                            : 'S',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile?.name ?? 'Guest Shopper',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile?.email ?? 'Sign in to sync orders & cart',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          if (profile != null && profile.phone.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              profile.phone,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined,
                          color: AppColors.primary),
                      title: const Text('Order History'),
                      subtitle:
                          const Text('Track current and past shoe orders'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: widget.onOpenOrdersTab,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.favorite_border_rounded,
                          color: AppColors.primary),
                      title: const Text('Saved Favorites'),
                      subtitle: Text(
                        '${auth.favoriteIds.length} favorite pairs saved',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showFavoritesSheet,
                    ),
                    if (auth.isAdmin) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings_outlined,
                            color: AppColors.primary),
                        title: const Text('Open Admin Dashboard'),
                        subtitle:
                            const Text('Manage inventory, categories & orders'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/admin'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Column(
                  children: [
                    Builder(
                      builder: (context) {
                        ThemeProvider? themeProvider;
                        try {
                          themeProvider = context.watch<ThemeProvider>();
                        } catch (_) {
                          themeProvider = null;
                        }
                        if (themeProvider == null) {
                          return const SizedBox.shrink();
                        }
                        return Column(
                          children: [
                            SwitchListTile(
                              secondary: const Icon(
                                Icons.dark_mode_outlined,
                                color: AppColors.primary,
                              ),
                              title: const Text('Dark Mode'),
                              subtitle: Text(
                                themeProvider.isDark
                                    ? 'Obsidian purple theme enabled'
                                    : 'Switch to dark obsidian theme',
                              ),
                              value: themeProvider.isDark,
                              onChanged: themeProvider.setDark,
                            ),
                            const Divider(height: 1),
                          ],
                        );
                      },
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_outlined,
                          color: AppColors.primary),
                      title: const Text('Order & Drop Notifications'),
                      subtitle:
                          const Text('Updates on shipping & new sneakers'),
                      value: _notificationsEnabled,
                      onChanged: (v) =>
                          setState(() => _notificationsEnabled = v),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.auto_awesome_outlined,
                          color: AppColors.primary),
                      title: const Text('Load Demo Store Catalog'),
                      subtitle: const Text(
                        'Preview sample shoes or seed starter Firestore data',
                      ),
                      onTap: () async {
                        final cat = context.read<CategoryProvider>();
                        final prod = context.read<ProductProvider>();
                        if (auth.isAdmin) {
                          await SeedService().seedSampleData();
                          await Future.wait([cat.load(), prod.load()]);
                        } else {
                          cat.loadDemoCategories();
                          prod.loadDemoProducts();
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Sample shoe catalog loaded.'),
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded,
                          color: AppColors.error),
                      title: const Text(
                        'Logout',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () async {
                        await auth.logout();
                        if (context.mounted) context.go('/login');
                      },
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
