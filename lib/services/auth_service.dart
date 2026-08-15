import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/user_profile.dart';

/// Thin Supabase wrapper. Anon key only — no service role.
class AuthService {
  AuthService();

  static const _deviceKeyPref = 'dang_device_key';
  static const _profileCachePref = 'dang_profile_cache_v1';

  SupabaseClient get _client => Supabase.instance.client;

  Session? get currentSession => _client.auth.currentSession;
  User? get currentUser => _client.auth.currentUser;
  bool get hasSession => currentSession != null;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    if (!SupabaseConfig.isConfigured) {
      debugPrint(
        'Supabase not configured. Pass SUPABASE_URL and SUPABASE_ANON_KEY '
        'via --dart-define.',
      );
      return;
    }
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> resetPassword(String email) {
    return _client.auth.resetPasswordForEmail(email.trim());
  }

  /// Fetches entitlement from server RPC (updates last_login_at).
  Future<UserProfile> fetchMyProfile() async {
    final raw = await _client.rpc('get_my_profile');
    final map = Map<String, dynamic>.from(raw as Map);
    final profile = UserProfile.fromJson(map);
    await cacheProfile(profile);
    return profile;
  }

  Future<void> registerThisDevice() async {
    final key = await getOrCreateDeviceKey();
    final platform = _platformLabel();
    await _client.rpc(
      'register_device',
      params: {
        'p_device_key': key,
        'p_device_name': platform,
        'p_platform': platform,
      },
    );
  }

  Future<String> getOrCreateDeviceKey() async {
    final prefs = await SharedPreferences.getInstance();
    var key = prefs.getString(_deviceKeyPref);
    if (key == null || key.length < 16) {
      key =
          'dk_${DateTime.now().microsecondsSinceEpoch}_'
          '${UniqueKeyish.random()}';
      await prefs.setString(_deviceKeyPref, key);
    }
    return key;
  }

  Future<void> cacheProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _profileCachePref,
      jsonEncode(profile.toCacheJson()),
    );
  }

  Future<UserProfile?> readCachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileCachePref);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return UserProfile.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileCachePref);
  }

  String _platformLabel() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }
}

/// Tiny non-crypto id helper (device key is not a secret credential).
class UniqueKeyish {
  static String random() {
    final n =
        DateTime.now().millisecondsSinceEpoch ^ identityHashCode(Object());
    return n.toRadixString(36);
  }
}
