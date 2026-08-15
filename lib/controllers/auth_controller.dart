import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';

enum AuthGateStatus {
  initializing,
  needsConfig,
  signedOut,
  active,
  expired,
  suspended,
}

class AuthController extends ChangeNotifier {
  AuthController({AuthService? service}) : _service = service ?? AuthService();

  final AuthService _service;
  StreamSubscription<AuthState>? _authSub;

  AuthGateStatus status = AuthGateStatus.initializing;
  UserProfile? profile;
  String? errorMessage;
  bool busy = false;
  bool offlineMode = false;

  bool get canUseEditor => status == AuthGateStatus.active;
  bool get isConfigured => SupabaseConfig.isConfigured;

  Future<void> bootstrap() async {
    status = AuthGateStatus.initializing;
    errorMessage = null;
    notifyListeners();

    if (!SupabaseConfig.isConfigured) {
      status = AuthGateStatus.needsConfig;
      notifyListeners();
      return;
    }

    await AuthService.initialize();

    _authSub?.cancel();
    _authSub = _service.authStateChanges.listen((data) {
      final event = data.event;
      if (event == AuthChangeEvent.signedOut) {
        unawaited(_onSignedOut());
      } else if (event == AuthChangeEvent.tokenRefreshed ||
          event == AuthChangeEvent.signedIn) {
        unawaited(refreshEntitlement(silent: true));
      }
    });

    if (_service.hasSession) {
      await refreshEntitlement();
    } else {
      status = AuthGateStatus.signedOut;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) async {
    if (!isConfigured) {
      errorMessage = 'supabase_not_configured';
      notifyListeners();
      return;
    }
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.signIn(email: email, password: password);
      await refreshEntitlement();
      try {
        await _service.registerThisDevice();
      } on PostgrestException catch (e) {
        final msg = e.message.toLowerCase();
        if (msg.contains('device limit')) {
          errorMessage = 'device_limit';
          await _service.signOut();
          status = AuthGateStatus.signedOut;
          profile = null;
        } else if (msg.contains('revoked')) {
          errorMessage = 'device_revoked';
          await _service.signOut();
          status = AuthGateStatus.signedOut;
          profile = null;
        } else if (msg.contains('suspended')) {
          status = AuthGateStatus.suspended;
        } else {
          debugPrint('register_device: $e');
        }
      }
    } on AuthException catch (e) {
      errorMessage = _mapAuthError(e);
      status = AuthGateStatus.signedOut;
    } catch (e) {
      errorMessage = 'unknown';
      debugPrint('signIn failed: $e');
      status = AuthGateStatus.signedOut;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    busy = true;
    notifyListeners();
    try {
      if (isConfigured) {
        await _service.signOut();
      }
      await _service.clearCachedProfile();
    } finally {
      profile = null;
      offlineMode = false;
      status = AuthGateStatus.signedOut;
      busy = false;
      errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> sendPasswordReset(String email) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.resetPassword(email);
    } on AuthException catch (e) {
      errorMessage = _mapAuthError(e);
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Online: RPC. Offline: cached profile if still within expiry.
  Future<void> refreshEntitlement({bool silent = false}) async {
    if (!isConfigured) {
      status = AuthGateStatus.needsConfig;
      notifyListeners();
      return;
    }
    if (!_service.hasSession) {
      status = AuthGateStatus.signedOut;
      profile = null;
      notifyListeners();
      return;
    }

    if (!silent) {
      busy = true;
      notifyListeners();
    }

    try {
      final remote = await _service.fetchMyProfile();
      profile = remote;
      offlineMode = false;
      status = _statusFromProfile(remote);
      try {
        await _service.registerThisDevice();
      } catch (e) {
        debugPrint('device refresh: $e');
      }
    } catch (e) {
      debugPrint('refreshEntitlement offline/fallback: $e');
      final cached = await _service.readCachedProfile();
      if (cached != null && _cacheStillValid(cached)) {
        profile = cached;
        offlineMode = true;
        status = _statusFromProfile(cached);
      } else if (cached != null && cached.isSuspended) {
        profile = cached;
        offlineMode = true;
        status = AuthGateStatus.suspended;
      } else if (cached != null) {
        profile = cached;
        offlineMode = true;
        status = AuthGateStatus.expired;
      } else {
        // Keep session but cannot verify — treat as signed out of premium.
        status = AuthGateStatus.expired;
        offlineMode = true;
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  bool _cacheStillValid(UserProfile p) {
    if (p.isSuspended) return false;
    if (p.subscriptionPlan == 'lifetime' &&
        p.subscriptionStatus == 'active' &&
        p.accountStatus == 'active') {
      return true;
    }
    final exp = p.subscriptionExpiresAt;
    if (exp == null) return false;
    return exp.isAfter(DateTime.now().toUtc());
  }

  AuthGateStatus _statusFromProfile(UserProfile p) {
    switch (p.effectiveStatus) {
      case 'active':
        // Re-check clock locally as defense in depth
        if (p.subscriptionPlan != 'lifetime') {
          final exp = p.subscriptionExpiresAt;
          if (exp != null && exp.isBefore(DateTime.now().toUtc())) {
            return AuthGateStatus.expired;
          }
        }
        if (p.accountStatus == 'suspended' ||
            p.accountStatus == 'disabled' ||
            p.subscriptionStatus == 'suspended') {
          return AuthGateStatus.suspended;
        }
        return AuthGateStatus.active;
      case 'suspended':
        return AuthGateStatus.suspended;
      case 'expired':
      default:
        return AuthGateStatus.expired;
    }
  }

  Future<void> _onSignedOut() async {
    profile = null;
    offlineMode = false;
    status = AuthGateStatus.signedOut;
    notifyListeners();
  }

  String _mapAuthError(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login') ||
        m.contains('invalid credentials') ||
        m.contains('email not confirmed')) {
      return 'invalid_credentials';
    }
    if (m.contains('network') || m.contains('failed host')) {
      return 'network';
    }
    return 'unknown';
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
