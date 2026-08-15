import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/locale_controller.dart';
import '../controllers/theme_controller.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import '../widgets/theme_mode_toggle.dart';

/// Warm palette matched to the sunset / Quran landscape login art.
/// Login chrome always uses light (white/gold) type over frosted glass.
class _LoginLook {
  static const gold = Color(0xFFE8B84A);
  static const goldSoft = Color(0xFFF0D78A);
  static const ink = Color(0xFF1A120C);
  static const text = Color(0xFFFFF8F0);
  static const muted = Color(0xFFE8DCC8);
  static const title = goldSoft;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.selectionClick();
    await context.read<AuthController>().signIn(_email.text, _password.text);
  }

  Future<void> _forgot() async {
    final t = context.read<LocaleController>().strings;
    final emailCtrl = TextEditingController(text: _email.text.trim());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: _LoginLook.ink,
          title: Text(
            t.forgotPasswordTitle,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: _LoginLook.text,
            ),
          ),
          content: TextField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: const TextStyle(
              color: _LoginLook.text,
              fontFamily: AppTheme.fontFamily,
            ),
            decoration: InputDecoration(
              labelText: t.emailLabel,
              labelStyle: const TextStyle(color: _LoginLook.muted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: _LoginLook.gold.withValues(alpha: 0.4),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _LoginLook.gold),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                t.close,
                style: const TextStyle(color: _LoginLook.muted),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _LoginLook.gold),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                t.sendResetLink,
                style: const TextStyle(color: _LoginLook.ink),
              ),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) {
      emailCtrl.dispose();
      return;
    }
    final email = emailCtrl.text.trim();
    emailCtrl.dispose();
    if (email.isEmpty) return;
    final auth = context.read<AuthController>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await auth.sendPasswordReset(email);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(t.resetEmailSent),
          backgroundColor: _LoginLook.ink,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(_errorText(t, auth.errorMessage)),
          backgroundColor: AppTheme.danger.withValues(alpha: 0.9),
        ),
      );
    }
  }

  String _errorText(AppStrings t, String? code) {
    return switch (code) {
      'invalid_credentials' => t.loginErrorCredentials,
      'network' => t.loginErrorNetwork,
      'device_limit' => t.loginErrorDeviceLimit,
      'device_revoked' => t.loginErrorDeviceRevoked,
      'supabase_not_configured' => t.supabaseNotConfigured,
      _ => t.loginErrorGeneric,
    };
  }

  Widget _loginCard(AppStrings t, AuthController auth, {required bool dark}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: dark ? 14 : 10,
          sigmaY: dark ? 14 : 10,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? [
                      AppTheme.loginGlassFill,
                      AppTheme.loginGlassFill.withValues(alpha: 0.32),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.16),
                      Colors.white.withValues(alpha: 0.05),
                    ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? 0.28 : 0.38),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.32 : 0.06),
                blurRadius: dark ? 24 : 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.appTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _LoginLook.title.withValues(alpha: 0.98),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      fontFamily: AppTheme.fontFamily,
                      shadows: const [
                        Shadow(
                          color: Colors.black54,
                          blurRadius: 8,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.loginTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _LoginLook.text,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      fontFamily: AppTheme.fontFamily,
                      shadows: [
                        Shadow(
                          color: Colors.black54,
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.loginSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _LoginLook.muted.withValues(alpha: 0.95),
                      fontSize: 11,
                      fontFamily: AppTheme.fontFamily,
                      shadows: const [
                        Shadow(
                          color: Colors.black45,
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Field(
                    controller: _email,
                    label: t.emailLabel,
                    dense: true,
                    dark: dark,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return t.fieldRequired;
                      }
                      if (!v.contains('@')) return t.emailInvalid;
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  _Field(
                    controller: _password,
                    label: t.passwordLabel,
                    dense: true,
                    dark: dark,
                    obscure: _obscure,
                    autofillHints: const [AutofillHints.password],
                    suffix: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: _LoginLook.muted,
                        size: 18,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return t.fieldRequired;
                      return null;
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: auth.busy ? null : _forgot,
                      child: Text(
                        t.forgotPassword,
                        style: const TextStyle(
                          color: _LoginLook.goldSoft,
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.danger.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        _errorText(t, auth.errorMessage),
                        style: TextStyle(
                          color: dark
                              ? const Color(0xFFFFB4B8)
                              : AppTheme.danger,
                          fontSize: 11,
                          fontFamily: AppTheme.fontFamily,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 40,
                    child: FilledButton(
                      onPressed: auth.busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _LoginLook.gold,
                        foregroundColor: _LoginLook.ink,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: auth.busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: _LoginLook.ink,
                              ),
                            )
                          : Text(
                              t.loginButton,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                fontFamily: AppTheme.fontFamily,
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

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleController>();
    final t = locale.strings;
    final auth = context.watch<AuthController>();
    final dark = context.watch<ThemeController>().isDark;
    final size = MediaQuery.sizeOf(context);
    final panelWidth = (size.width * 0.34).clamp(260.0, 320.0);
    final leftWidth = (size.width * 0.38).clamp(240.0, 380.0);

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0B0D11) : const Color(0xFFF6EEE2),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 1.6, sigmaY: 1.6),
            child: Transform.scale(
              scale: 1.03,
              child: Image.asset(
                AppTheme.loginBgAsset,
                key: ValueKey(AppTheme.loginBgAsset),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                alignment: const Alignment(0, -0.12),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: dark
                    ? [
                        Colors.black.withValues(alpha: 0.28),
                        Colors.black.withValues(alpha: 0.06),
                        Colors.black.withValues(alpha: 0.32),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.08),
                        Colors.transparent,
                        Colors.white.withValues(alpha: 0.04),
                      ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              // Force physical LTR layout so "left" / "right" stay stable
              // even when UI language is RTL.
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: leftWidth,
                      child: Directionality(
                        textDirection: locale.textDirection,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Animation stays fixed â€” language menu overlays it
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 36),
                                child: SizedBox(
                                  height: (size.height * 0.42).clamp(
                                    160.0,
                                    280.0,
                                  ),
                                  width: leftWidth,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Lottie.asset(
                                        AppTheme.welcomeLottieAsset,
                                        key: ValueKey(
                                          AppTheme.welcomeLottieAsset,
                                        ),
                                        fit: BoxFit.contain,
                                        alignment: Alignment.center,
                                        repeat: true,
                                        frameRate: FrameRate.max,
                                      ),
                                      Text(
                                        t.welcomeShort,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: _LoginLook.text,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w800,
                                          fontFamily: AppTheme.fontFamily,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black54,
                                              blurRadius: 10,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              left: 0,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _LoginLanguageBar(
                                    selected: locale.language,
                                    dark: dark,
                                    onSelect: (lang) {
                                      HapticFeedback.selectionClick();
                                      locale.setLanguage(lang);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  const ThemeModeToggle(
                                    compact: true,
                                    showLabel: false,
                                    frosted: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: panelWidth,
                      child: Directionality(
                        textDirection: locale.textDirection,
                        child: Center(
                          child: SingleChildScrollView(
                            child: _loginCard(t, auth, dark: dark),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _LoginLanguageBar extends StatefulWidget {
  const _LoginLanguageBar({
    required this.selected,
    required this.onSelect,
    required this.dark,
  });

  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelect;
  final bool dark;

  @override
  State<_LoginLanguageBar> createState() => _LoginLanguageBarState();
}

class _LoginLanguageBarState extends State<_LoginLanguageBar> {
  bool _open = false;

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _open = !_open);
  }

  void _pick(AppLanguage lang) {
    widget.onSelect(lang);
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final panel = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: dark ? 12 : 8,
          sigmaY: dark ? 12 : 8,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? [
                      AppTheme.loginGlassFill,
                      AppTheme.loginGlassFill.withValues(alpha: 0.3),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.14),
                      Colors.white.withValues(alpha: 0.04),
                    ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? 0.35 : 0.38),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 100, maxWidth: 124),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _toggle,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.selected.nativeLabel,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _LoginLook.text,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFamily: AppTheme.fontFamily,
                                shadows: [
                                  Shadow(
                                    color: Colors.black45,
                                    blurRadius: 4,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Icon(
                            _open
                                ? Icons.expand_less_rounded
                                : Icons.public_rounded,
                            color: _LoginLook.goldSoft,
                            size: 17,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_open) ...[
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  for (final lang in AppLanguage.values)
                    Material(
                      color: lang == widget.selected
                          ? _LoginLook.gold.withValues(alpha: 0.88)
                          : Colors.transparent,
                      child: InkWell(
                        onTap: () => _pick(lang),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(
                            lang.nativeLabel,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: lang == widget.selected
                                  ? _LoginLook.ink
                                  : _LoginLook.text,
                              fontSize: 12,
                              fontWeight: lang == widget.selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              fontFamily: AppTheme.fontFamily,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    // Keep closed-header height in the Row so the theme toggle never drops;
    // the open menu overlays downward instead of expanding the row.
    return SizedBox(
      width: 124,
      height: 36,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: panel,
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.dark,
    this.obscure = false,
    this.dense = false,
    this.keyboardType,
    this.autofillHints,
    this.suffix,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool dark;
  final bool obscure;
  final bool dense;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      validator: validator,
      onFieldSubmitted: onSubmitted,
      style: TextStyle(
        color: _LoginLook.text,
        fontFamily: AppTheme.fontFamily,
        fontSize: dense ? 13 : 14,
      ),
      cursorColor: _LoginLook.gold,
      decoration: InputDecoration(
        labelText: label,
        isDense: dense,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: dense ? 10 : 14,
        ),
        labelStyle: TextStyle(
          color: _LoginLook.muted.withValues(alpha: 0.95),
          fontFamily: AppTheme.fontFamily,
          fontSize: dense ? 12 : 13,
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: dark ? 0.10 : 0.10),
        suffixIcon: suffix,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: Colors.white.withValues(alpha: dark ? 0.28 : 0.32),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _LoginLook.gold, width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppTheme.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppTheme.danger, width: 1.3),
        ),
        errorStyle: const TextStyle(fontSize: 10, color: Color(0xFFFFB4B8)),
      ),
    );
  }
}
