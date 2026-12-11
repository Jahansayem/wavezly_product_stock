class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.code,
    required this.titleBn,
    required this.descriptionBn,
    required this.priceBdt,
    this.originalPriceBdt,
    this.badgeBn,
    this.footerBn,
    required this.isFeatured,
    required this.isLifetime,
    this.durationMonths,
  });

  final String id;
  final String code;
  final String titleBn;
  final String descriptionBn;
  final num priceBdt;
  final num? originalPriceBdt;
  final String? badgeBn;

  /// Optional right-aligned line under the card, e.g. "সীমিত সময়ের জন্য".
  final String? footerBn;
  final bool isFeatured;
  final bool isLifetime;
  final int? durationMonths;

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlan(
      id: json['id'] as String,
      code: json['code'] as String,
      titleBn: json['title_bn'] as String,
      descriptionBn: json['description_bn'] as String,
      priceBdt: json['price_bdt'] as num,
      originalPriceBdt: json['original_price_bdt'] as num?,
      badgeBn: json['badge_bn'] as String?,
      footerBn: json['footer_bn'] as String?,
      isFeatured: json['is_featured'] as bool? ?? false,
      isLifetime: json['is_lifetime'] as bool? ?? false,
      durationMonths: json['duration_months'] as int?,
    );
  }
}

class SubscriptionPaymentChannel {
  const SubscriptionPaymentChannel({
    required this.id,
    required this.method,
    required this.labelBn,
    required this.accountNumber,
    this.instructionsBn,
  });

  final String id;
  final String method;
  final String labelBn;
  final String accountNumber;
  final String? instructionsBn;

  factory SubscriptionPaymentChannel.fromJson(Map<String, dynamic> json) {
    return SubscriptionPaymentChannel(
      id: json['id'] as String,
      method: json['method'] as String,
      labelBn: json['label_bn'] as String,
      accountNumber: json['account_number'] as String,
      instructionsBn: json['instructions_bn'] as String?,
    );
  }
}

class SubscriptionPaymentRequest {
  const SubscriptionPaymentRequest({
    required this.id,
    required this.planTitleBn,
    required this.amountBdt,
    required this.status,
    required this.transactionId,
    required this.createdAt,
  });

  final String id;
  final String planTitleBn;
  final num amountBdt;
  final String status;
  final String transactionId;
  final DateTime createdAt;

  factory SubscriptionPaymentRequest.fromJson(Map<String, dynamic> json) {
    return SubscriptionPaymentRequest(
      id: json['id'] as String,
      planTitleBn: json['plan_title_bn'] as String,
      amountBdt: json['amount_bdt'] as num,
      status: json['status'] as String,
      transactionId: json['transaction_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class SubscriptionCatalog {
  const SubscriptionCatalog({
    required this.plans,
    required this.channels,
    this.pendingRequest,
  });

  final List<SubscriptionPlan> plans;
  final List<SubscriptionPaymentChannel> channels;
  final SubscriptionPaymentRequest? pendingRequest;
}
