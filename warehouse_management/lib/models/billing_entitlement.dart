class BillingEntitlement {
  final String status;
  final String? planCode;
  final String? planName;
  final DateTime? trialEndsAt;
  final DateTime? graceEndsAt;
  final DateTime? subscriptionEndsAt;
  final bool readOnly;
  final String? supportChannel;
  final String? supportContact;
  final DateTime? updatedAt;

  const BillingEntitlement({
    required this.status,
    this.planCode,
    this.planName,
    this.trialEndsAt,
    this.graceEndsAt,
    this.subscriptionEndsAt,
    required this.readOnly,
    this.supportChannel,
    this.supportContact,
    this.updatedAt,
  });

  factory BillingEntitlement.fromJson(Map<String, dynamic> json) {
    return BillingEntitlement(
      status: json['status'] as String? ?? 'pending_assignment',
      planCode: json['plan_code'] as String?,
      planName: json['plan_name'] as String?,
      trialEndsAt: _parseDateTime(json['trial_ends_at']),
      graceEndsAt: _parseDateTime(json['grace_ends_at']),
      subscriptionEndsAt: _parseDateTime(json['subscription_ends_at']),
      readOnly: json['read_only'] as bool? ?? false,
      supportChannel: json['support_channel'] as String?,
      supportContact: json['support_contact'] as String?,
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'plan_code': planCode,
      'plan_name': planName,
      'trial_ends_at': trialEndsAt?.toIso8601String(),
      'grace_ends_at': graceEndsAt?.toIso8601String(),
      'subscription_ends_at': subscriptionEndsAt?.toIso8601String(),
      'read_only': readOnly,
      'support_channel': supportChannel,
      'support_contact': supportContact,
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  bool get isTrialing => status == 'trialing';
  bool get isGrace => status == 'grace';

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}
