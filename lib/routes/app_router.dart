import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../admin/admin_login_screen.dart';
import '../admin/admin_shell.dart';
import '../driver/driver_dashboard_screen.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/customer/addresses_screen.dart';
import '../screens/customer/customer_shell.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/splash/splash_screen.dart';

/// Declarative GoRouter configuration with Customer, Driver, and Admin role guards.
class AppRouter {
  AppRouter._();

  static String _homeForRole(AuthProvider authProvider) {
    if (authProvider.isAdmin) return '/admin';
    if (authProvider.isDriver) return '/driver';
    return '/home';
  }

  static GoRouter create(AuthProvider authProvider) {
    return GoRouter(
      initialLocation: kIsWeb ? '/login' : '/splash',
      refreshListenable: authProvider,
      redirect: (context, state) {
        final location = state.matchedLocation;
        const publicRoutes = {
          '/splash',
          '/onboarding',
          '/login',
          '/register',
          '/home',
          '/admin-login',
        };

        if (!authProvider.initialized) {
          return null;
        }

        if (location == '/') {
          if (!authProvider.isAuthenticated) {
            return '/splash';
          }
          return _homeForRole(authProvider);
        }

        if (location == '/admin') {
          if (!authProvider.isAuthenticated || !authProvider.isAdmin) {
            return '/admin-login';
          }
          return null;
        }

        if (location == '/driver') {
          if (!authProvider.isAuthenticated || !authProvider.isDriver) {
            return '/login';
          }
          return null;
        }

        if (!authProvider.isAuthenticated && !publicRoutes.contains(location)) {
          return '/login';
        }

        if (authProvider.isAuthenticated &&
            (location == '/login' ||
                location == '/register' ||
                location == '/onboarding')) {
          return _homeForRole(authProvider);
        }

        if (authProvider.isAuthenticated &&
            authProvider.isAdmin &&
            location == '/admin-login') {
          return '/admin';
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/splash',
          builder: (_, __) => const SplashScreen(),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (_, __) => const OnboardingScreen(),
        ),
        GoRoute(
          path: '/login',
          builder: (_, __) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (_, __) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/home',
          builder: (_, state) {
            final tab = state.uri.queryParameters['tab'];
            final initialTab = switch (tab) {
              'categories' => 1,
              'cart' => 2,
              'orders' => 3,
              'profile' => 4,
              _ => 0,
            };
            return CustomerShell(initialTab: initialTab);
          },
        ),
        GoRoute(
          path: '/addresses',
          builder: (_, __) => const AddressesScreen(),
        ),
        GoRoute(
          path: '/driver',
          builder: (_, __) => const DriverDashboardScreen(),
        ),
        GoRoute(
          path: '/admin-login',
          builder: (_, __) => const AdminLoginScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (_, __) => const AdminShell(),
        ),
      ],
    );
  }
}
