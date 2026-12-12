import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../config/theme.dart';
import '../core/constants/app_constants.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../routes/app_router.dart';

/// Root Material 3 application configured with GoRouter and Provider.
class SmartShoeStoreApp extends StatefulWidget {
  const SmartShoeStoreApp({super.key});

  @override
  State<SmartShoeStoreApp> createState() => _SmartShoeStoreAppState();
}

class _SmartShoeStoreAppState extends State<SmartShoeStoreApp> {
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _router ??= AppRouter.create(context.read<AuthProvider>());
  }

  @override
  void dispose() {
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;
    return MaterialApp.router(
      title: '${AppConstants.appName} — ${AppConstants.tagline}',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: _router,
    );
  }
}
