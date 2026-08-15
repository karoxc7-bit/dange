import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/locale_controller.dart';
import '../theme/app_theme.dart';

class SubscriptionBlockedScreen extends StatelessWidget {
  const SubscriptionBlockedScreen({
    super.key,
    required this.kind,
  });

  /// `expired` | `suspended` | `config`
  final String kind;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final auth = context.watch<AuthController>();

    final title = switch (kind) {
      'suspended' => t.accountSuspendedTitle,
      'config' => t.supabaseNotConfiguredTitle,
      _ => t.subscriptionExpiredTitle,
    };
    final body = switch (kind) {
      'suspended' => t.accountSuspendedBody,
      'config' => t.supabaseNotConfiguredBody,
      _ => t.subscriptionExpiredBody,
    };
    final icon = switch (kind) {
      'suspended' => Icons.block_rounded,
      'config' => Icons.settings_ethernet_rounded,
      _ => Icons.timer_off_rounded,
    };
    final color = switch (kind) {
      'suspended' => AppTheme.danger,
      'config' => AppTheme.warning,
      _ => AppTheme.warning,
    };

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 48, color: color),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
                      height: 1.45,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                  if (auth.profile?.email != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      auth.profile!.email,
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontFamily: AppTheme.fontFamily,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  if (kind != 'config') ...[
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton(
                        onPressed: auth.busy
                            ? null
                            : () => auth.refreshEntitlement(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.accent,
                        ),
                        child: Text(
                          t.retryCheck,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton(
                      onPressed: auth.busy ? null : () => auth.signOut(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textPrimary,
                        side: BorderSide(color: AppTheme.border),
                      ),
                      child: Text(
                        t.logout,
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
