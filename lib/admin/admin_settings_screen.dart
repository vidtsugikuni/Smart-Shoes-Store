import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/payment_methods.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../providers/theme_provider.dart';
import '../services/seed_service.dart';

/// Admin Settings screen with bank account settings (ABA & ACLEDA), Firestore sample data seeder, and logout.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  bool _seeding = false;
  bool _savingBank = false;
  late final TextEditingController _abaNameController;
  late final TextEditingController _abaNumberController;
  late final TextEditingController _abaKhqrController;
  late final TextEditingController _acledaNameController;
  late final TextEditingController _acledaNumberController;
  late final TextEditingController _acledaKhqrController;

  @override
  void initState() {
    super.initState();
    final current = context.read<OrderProvider>().paymentSettings;
    _abaNameController = TextEditingController(text: current.abaAccountName);
    _abaNumberController =
        TextEditingController(text: current.abaAccountNumber);
    _abaKhqrController = TextEditingController(text: current.abaKhqrId);
    _acledaNameController =
        TextEditingController(text: current.acledaAccountName);
    _acledaNumberController =
        TextEditingController(text: current.acledaAccountNumber);
    _acledaKhqrController = TextEditingController(text: current.acledaKhqrId);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBankSettings());
  }

  @override
  void dispose() {
    _abaNameController.dispose();
    _abaNumberController.dispose();
    _abaKhqrController.dispose();
    _acledaNameController.dispose();
    _acledaNumberController.dispose();
    _acledaKhqrController.dispose();
    super.dispose();
  }

  Future<void> _loadBankSettings() async {
    final orders = context.read<OrderProvider>();
    await orders.loadPaymentSettings();
    if (!mounted) return;
    final s = orders.paymentSettings;
    _abaNameController.text = s.abaAccountName;
    _abaNumberController.text = s.abaAccountNumber;
    _abaKhqrController.text = s.abaKhqrId;
    _acledaNameController.text = s.acledaAccountName;
    _acledaNumberController.text = s.acledaAccountNumber;
    _acledaKhqrController.text = s.acledaKhqrId;
  }

  Future<void> _saveBankSettings() async {
    setState(() => _savingBank = true);
    try {
      final updated = BankPaymentSettings(
        abaAccountName: _abaNameController.text.trim(),
        abaAccountNumber: _abaNumberController.text.trim(),
        abaKhqrId: _abaKhqrController.text.trim(),
        acledaAccountName: _acledaNameController.text.trim(),
        acledaAccountNumber: _acledaNumberController.text.trim(),
        acledaKhqrId: _acledaKhqrController.text.trim(),
      );
      await context.read<OrderProvider>().savePaymentSettings(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ABA & ACLEDA merchant settings saved!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _savingBank = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool updating = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Change Admin Password'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: true,
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Current password is required'
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Current Password',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: true,
                    validator: (v) => (v == null || v.length < 8)
                        ? 'Use at least 8 characters'
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'New Password (min 8 chars)',
                      prefixIcon: Icon(Icons.vpn_key_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: true,
                    validator: (v) =>
                        v != newCtrl.text ? 'Passwords do not match' : null,
                    decoration: const InputDecoration(
                      labelText: 'Confirm New Password',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: updating ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: updating
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setModalState(() => updating = true);
                      try {
                        await context.read<AuthProvider>().changePassword(
                              currentPassword: currentCtrl.text,
                              newPassword: newCtrl.text,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Admin password updated securely.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => updating = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
              child: Text(updating ? 'Updating...' : 'Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendPasswordReset() async {
    final email = context.read<AuthProvider>().profile?.email ?? '';
    if (email.isEmpty) return;
    try {
      await context.read<AuthProvider>().resetPassword(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Password reset email sent to $email')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _seedFirestore() async {
    setState(() => _seeding = true);
    try {
      await SeedService().seedSampleData(overwrite: true);
      if (!mounted) return;
      await Future.wait([
        context.read<CategoryProvider>().load(activeOnly: false),
        context.read<ProductProvider>().load(activeOnly: false),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sample categories and shoe products seeded to Cloud Firestore!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Admin Settings',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.ink(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Configure store catalog tools, account preferences, and sample data.',
          style: TextStyle(color: AppColors.muted(context)),
        ),
        const SizedBox(height: 20),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.tint(context),
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                color: AppColors.primary,
              ),
            ),
            title: Text(
              auth.profile?.name ?? 'Store Administrator',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            subtitle: Text(
              '${auth.profile?.email ?? ''}\nRole: ${auth.profile?.role ?? 'admin'}',
            ),
            isThreeLine: true,
          ),
        ),
        Builder(
          builder: (context) {
            ThemeProvider? themeProvider;
            try {
              themeProvider = context.watch<ThemeProvider>();
            } catch (_) {
              themeProvider = null;
            }
            if (themeProvider == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Card(
                child: SwitchListTile(
                  secondary: const Icon(
                    Icons.dark_mode_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Dark Mode'),
                  subtitle: Text(
                    themeProvider.isDark
                        ? 'Admin Portal is using Dark Obsidian theme'
                        : 'Switch Admin Portal to Dark Mode',
                  ),
                  value: themeProvider.isDark,
                  onChanged: themeProvider.setDark,
                ),
              ),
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
            if (localeProvider == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.language_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Language / ភាសា'),
                  subtitle: Text(localeProvider.displayName),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('EN')),
                      ButtonSegment(value: 'km', label: Text('ខ្មែរ')),
                    ],
                    selected: {localeProvider.languageCode},
                    onSelectionChanged: (s) =>
                        localeProvider?.setLanguage(s.first),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account Security',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Rotate your administrator password securely through Firebase Authentication.',
                  style: TextStyle(color: AppColors.muted(context)),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _showChangePasswordDialog,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(190, 44),
                      ),
                      icon: const Icon(Icons.lock_reset_rounded),
                      label: const Text('Change Password'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _sendPasswordReset,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(210, 44),
                      ),
                      icon: const Icon(Icons.mark_email_read_outlined),
                      label: const Text('Send Reset Email'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bank Payment Accounts (ABA & ACLEDA)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Configure your merchant accounts shown on Checkout KHQR for ABA Bank and ACLEDA Bank.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                const Text(
                  'ABA Bank (KHQR / ABA Pay)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF005E7C),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _abaNameController,
                  decoration: const InputDecoration(
                    labelText: 'ABA Account Name',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _abaNumberController,
                        decoration: const InputDecoration(
                          labelText: 'ABA Account Number',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _abaKhqrController,
                        decoration: const InputDecoration(
                          labelText: 'ABA KHQR ID',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'ACLEDA Bank (KHQR / ToanChet)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B365D),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _acledaNameController,
                  decoration: const InputDecoration(
                    labelText: 'ACLEDA Account Name',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _acledaNumberController,
                        decoration: const InputDecoration(
                          labelText: 'ACLEDA Account Number',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _acledaKhqrController,
                        decoration: const InputDecoration(
                          labelText: 'ACLEDA KHQR ID',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _savingBank ? null : _saveBankSettings,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(220, 46),
                  ),
                  icon: const Icon(Icons.account_balance_outlined),
                  label: Text(
                    _savingBank
                        ? 'Saving Bank Settings...'
                        : 'Save Bank Settings',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sample Store Data',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Populate Firestore with starter categories (Sneakers, Running, Basketball, Sports, Casual) and 10 sample shoe listings.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _seeding ? null : _seedFirestore,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(220, 46),
                  ),
                  icon: const Icon(Icons.cloud_sync_outlined),
                  label: Text(
                    _seeding
                        ? 'Seeding Firestore...'
                        : 'Seed Sample Store Data',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Preview Customer Storefront'),
                subtitle: const Text(AppConstants.tagline),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/home'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Sign Out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  await auth.logout();
                  if (context.mounted) context.go('/admin-login');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
