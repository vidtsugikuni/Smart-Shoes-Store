import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../admin/admin_login_screen.dart';
import '../admin/admin_shell.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/customer/customer_shell.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/splash/splash_screen.dart';

/// Declarative GoRouter configuration with customer and admin role guards.
class AppRouter {
  AppRouter._();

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
          return authProvider.isAdmin ? '/admin' : '/home';
        }

        if (location == '/admin') {
          if (!authProvider.isAuthenticated || !authProvider.isAdmin) {
            return '/admin-login';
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
          return authProvider.isAdmin ? '/admin' : '/home';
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
