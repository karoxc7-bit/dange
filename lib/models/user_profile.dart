class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.subscriptionPlan,
    required this.subscriptionStatus,
    required this.subscriptionExpiresAt,
    required this.accountStatus,
    required this.effectiveStatus,
    this.maxDevices = 2,
    this.createdAt,
    this.updatedAt,
    this.lastLoginAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String subscriptionPlan;
  final String subscriptionStatus;
  final DateTime? subscriptionExpiresAt;
  final String accountStatus;

  /// Server-computed: active | expired | suspended
  final String effectiveStatus;
  final int maxDevices;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLoginAt;

  bool get isActive => effectiveStatus == 'active';
  bool get isExpired => effectiveStatus == 'expired';
  bool get isSuspended => effectiveStatus == 'suspended';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    DateTime? parseTs(dynamic v) {
      if (v == null) return null;
      if (v is DateTime) return v;
      return DateTime.tryParse(v.toString());
    }

    return UserProfile(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      subscriptionPlan: json['subscription_plan']?.toString() ?? 'annual',
      subscriptionStatus: json['subscription_status']?.toString() ?? 'expired',
      subscriptionExpiresAt: parseTs(json['subscription_expires_at']),
      accountStatus: json['account_status']?.toString() ?? 'active',
      effectiveStatus: json['effective_status']?.toString() ??
          _computeLocalEffective(json),
      maxDevices: (json['max_devices'] as num?)?.toInt() ?? 2,
      createdAt: parseTs(json['created_at']),
      updatedAt: parseTs(json['updated_at']),
      lastLoginAt: parseTs(json['last_login_at']),
    );
  }

  static String _computeLocalEffective(Map<String, dynamic> json) {
    final account = json['account_status']?.toString() ?? 'active';
    final status = json['subscription_status']?.toString() ?? 'expired';
    final plan = json['subscription_plan']?.toString() ?? 'annual';
    final exp = json['subscription_expires_at'] != null
        ? DateTime.tryParse(json['subscription_expires_at'].toString())
        : null;

    if (account == 'suspended' || account == 'disabled' || status == 'suspended') {
      return 'suspended';
    }
    if (plan == 'lifetime' && status == 'active' && account == 'active') {
      return 'active';
    }
    if (exp != null && exp.isBefore(DateTime.now().toUtc())) {
      return 'expired';
    }
    if (status == 'expired') return 'expired';
    if (status == 'active' && account == 'active') return 'active';
    return 'expired';
  }

  Map<String, dynamic> toCacheJson() => {
        'id': id,
        'email': email,
        'full_name': fullName,
        'subscription_plan': subscriptionPlan,
        'subscription_status': subscriptionStatus,
        'subscription_expires_at': subscriptionExpiresAt?.toIso8601String(),
        'account_status': accountStatus,
        'effective_status': effectiveStatus,
        'max_devices': maxDevices,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
        'last_login_at': lastLoginAt?.toIso8601String(),
      };
}
