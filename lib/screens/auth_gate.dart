import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/theme_controller.dart';
import '../theme/app_theme.dart';
import 'editor_screen.dart';
import 'login_screen.dart';
import 'subscription_blocked_screen.dart';

/// Routes session → entitlement → editor / login / blocked.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // Keep gate + children in sync with AppTheme static palette.
    context.watch<ThemeController>();
    final auth = context.watch<AuthController>();

    switch (auth.status) {
      case AuthGateStatus.initializing:
        return Scaffold(
          backgroundColor: AppTheme.bg,
          body: Center(
            child: CircularProgressIndicator(color: AppTheme.accent),
          ),
        );
      case AuthGateStatus.needsConfig:
        return const SubscriptionBlockedScreen(kind: 'config');
      case AuthGateStatus.signedOut:
        return const LoginScreen();
      case AuthGateStatus.expired:
        return const SubscriptionBlockedScreen(kind: 'expired');
      case AuthGateStatus.suspended:
        return const SubscriptionBlockedScreen(kind: 'suspended');
      case AuthGateStatus.active:
        return const EditorScreen();
    }
  }
}
