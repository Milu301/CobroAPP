import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_providers.dart';
import 'core/auth/auth_controller.dart';
import 'ui/theme/app_theme.dart';

import 'features/splash/splash_screen.dart';
import 'features/auth/login_choice_screen.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/auth/vendor_login_screen.dart';
import 'features/blocked/subscription_expired_screen.dart';
import 'features/blocked/device_mismatch_screen.dart';
import 'features/admin/admin_home.dart';
import 'features/vendor/vendor_home.dart';

void main() {
  runApp(const ProviderScope(child: CobrosApp()));
}

class CobrosApp extends ConsumerWidget {
  const CobrosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routes: {
        '/': (_) => const RootGate(),
        '/login/admin': (_) => const AdminLoginScreen(),
        '/login/vendor': (_) => const VendorLoginScreen(),
      },
    );
  }
}

class RootGate extends ConsumerWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(authProvider);
    final status = st.status;

    if (status == AuthStatus.unknown) {
      return const SplashScreen();
    }

    if (status == AuthStatus.unauthenticated) {
      return const LoginChoiceScreen();
    }

    if (status == AuthStatus.subscriptionExpired) {
      return const SubscriptionExpiredScreen();
    }

    if (status == AuthStatus.deviceMismatch) {
      return const DeviceMismatchScreen();
    }

    if (status == AuthStatus.admin) {
      return const AdminHome();
    }

    if (status == AuthStatus.vendor) {
      return const VendorHome();
    }

    // Fallback ultra seguro
    return const LoginChoiceScreen();
  }
}
