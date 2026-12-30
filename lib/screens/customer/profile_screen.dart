import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../localization/app_strings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/seed_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/shoe_image.dart';
import 'addresses_screen.dart';
import 'wishlist_screen.dart';

/// Customer Profile Screen with User Info, Order History link, Favorites, Settings, and Logout.
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onOpenOrdersTab;

  const ProfileScreen({super.key, this.onOpenOrdersTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notificationsEnabled = true;

  Future<void> _showProfilePhotoDialog() async {
    final auth = context.read<AuthProvider>();
    final profile = auth.profile;
    if (profile == null) return;

    XFile? pickedFile;
    Uint8List? previewBytes;
    bool uploading = false;
    double progress = 0.0;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Profile Photo'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (previewBytes != null)
                  ClipOval(
                    child: Image.memory(
                      previewBytes!,
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                    ),
                  )
                else if (profile.photoUrl.isNotEmpty)
                  ClipOval(
                    child: SizedBox(
                      width: 96,
                      height: 96,
                      child: ShoeImage(
                        imageUrl: profile.photoUrl,
                        borderRadius: 48,
                        fallbackIconSize: 36,
                      ),
                    ),
                  )
                else
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.tint(context),
                    child: Text(
                      profile.name.isNotEmpty
                          ? profile.name[0].toUpperCase()
                          : 'S',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'JPG, JPEG, PNG, or WebP (max 5 MB)',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: uploading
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
                                  previewBytes = bytes;
                                  errorMsg = null;
                                });
                              } catch (e) {
                                setModalState(() => errorMsg = e.toString());
                              }
                            },
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(
                        profile.photoUrl.isNotEmpty
                            ? 'Replace Photo'
                            : 'Choose Photo',
                      ),
                    ),
                    if (profile.photoUrl.isNotEmpty)
                      TextButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                setModalState(() {
                                  uploading = true;
                                  errorMsg = null;
                                });
                                try {
                                  await auth.updateProfilePhoto(
                                    removePhoto: true,
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Profile photo removed.'),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    setModalState(() {
                                      uploading = false;
                                      errorMsg = e.toString();
                                    });
                                  }
                                }
                              },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.error,
                        ),
                        label: const Text(
                          'Remove',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                if (uploading) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: progress > 0 ? progress : null,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Uploading... ${(progress * 100).round()}%',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: uploading ? null : () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            if (pickedFile != null)
              ElevatedButton(
                onPressed: uploading
                    ? null
                    : () async {
                        setModalState(() {
                          uploading = true;
                          errorMsg = null;
                        });
                        try {
                          await auth.updateProfilePhoto(
                            newPhotoFile: pickedFile,
                            onUploadProgress: (p) {
                              if (ctx.mounted) {
                                setModalState(() => progress = p);
                              }
                            },
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile photo updated.'),
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setModalState(() {
                              uploading = false;
                              errorMsg = e.toString();
                            });
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(110, 42),
                ),
                child: const Text('Upload'),
              ),
          ],
        ),
      ),
    );
  }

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
                    GestureDetector(
                      onTap: profile != null ? _showProfilePhotoDialog : null,
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: Colors.white,
                            child:
                                (profile != null && profile.photoUrl.isNotEmpty)
                                    ? ClipOval(
                                        child: SizedBox(
                                          width: 64,
                                          height: 64,
                                          child: ShoeImage(
                                            imageUrl: profile.photoUrl,
                                            borderRadius: 32,
                                            fallbackIconSize: 28,
                                          ),
                                        ),
                                      )
                                    : Text(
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
                          if (profile != null)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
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
                      leading: const Icon(Icons.location_on_outlined,
                          color: AppColors.primary),
                      title: const Text('Delivery Addresses'),
                      subtitle: const Text(
                        'Manage Cambodia delivery locations & map pins',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddressesScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.favorite_border_rounded,
                          color: AppColors.primary),
                      title: Text(AppStrings.of(context, 'saved_favorites')),
                      subtitle: Text(
                        '${auth.favoriteIds.length} favorite pairs saved',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const WishlistScreen(),
                        ),
                      ),
                    ),
                    if (auth.isDriver) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.delivery_dining_rounded,
                            color: AppColors.primary),
                        title: const Text('Open Driver Dashboard'),
                        subtitle: const Text(
                          'View assigned deliveries, live GPS & COD',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/driver'),
                      ),
                    ],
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
                    Builder(
                      builder: (context) {
                        LocaleProvider? localeProvider;
                        try {
                          localeProvider = context.watch<LocaleProvider>();
                        } catch (_) {
                          localeProvider = null;
                        }
                        if (localeProvider == null) {
                          return const SizedBox.shrink();
                        }
                        return Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                Icons.language_rounded,
                                color: AppColors.primary,
                              ),
                              title: Text(AppStrings.of(context, 'language')),
                              subtitle: Text(localeProvider.displayName),
                              trailing: SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(value: 'en', label: Text('EN')),
                                  ButtonSegment(
                                      value: 'km', label: Text('ខ្មែរ')),
                                ],
                                selected: {localeProvider.languageCode},
                                onSelectionChanged: (set) =>
                                    localeProvider?.setLanguage(set.first),
                              ),
                            ),
                            const Divider(height: 1),
                          ],
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.help_outline_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text(AppStrings.of(context, 'help_support')),
                      subtitle: const Text(
                        'Delivery help, KHQR support & sizing info',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('M3 Shoes Store Support'),
                          content: const Text(
                            '• Delivery Zones: Phnom Penh (\$1.50), Nearby (\$2.50), Provinces (\$3.00). Free on orders \$80+.\n'
                            '• Payments: Cash On Delivery, ABA KHQR, ACLEDA KHQR.\n'
                            '• Delivery OTP: Generate your 6-digit code in Order Tracking and share only when your shoes arrive.\n'
                            '• Need help? Report an issue directly inside Order Tracking.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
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
