import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wavezly/config/supabase_config.dart';
import 'package:wavezly/models/subscription_purchase.dart';

abstract class SubscriptionPurchaseGateway {
  Future<SubscriptionCatalog> loadCatalog();

  Future<SubscriptionPaymentRequest> submitRequest({
    required SubscriptionPlan plan,
    required SubscriptionPaymentChannel channel,
    required String transactionId,
  });
}

/// Online payment through the EPS gateway (the eps_checkout function).
abstract class EpsCheckoutGateway {
  /// Starts a payment for [plan]; returns the EPS page to open.
  Future<EpsCheckoutStart> startEpsCheckout(SubscriptionPlan plan);

  /// The request's status after EPS re-checks it: pending, approved or
  /// rejected.
  Future<String> epsCheckoutStatus(String merchantTransactionId);
}

class EpsCheckoutStart {
  const EpsCheckoutStart({
    required this.redirectUrl,
    required this.merchantTransactionId,
  });

  final Uri redirectUrl;
  final String merchantTransactionId;
}

class SubscriptionPurchaseService
    implements SubscriptionPurchaseGateway, EpsCheckoutGateway {
  SubscriptionPurchaseService({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient _client;

  @override
  Future<SubscriptionCatalog> loadCatalog() async {
    final ownerId = await _effectiveOwnerId();
    final responses = await Future.wait<dynamic>([
      _client
          .from('subscription_plans')
          .select()
          .eq('is_active', true)
          .order('display_order', ascending: true),
      _client
          .from('subscription_payment_channels')
          .select()
          .eq('is_active', true)
          .order('display_order', ascending: true),
      _client
          .from('subscription_payment_requests')
          .select()
          .eq('effective_owner_id', ownerId)
          .eq('status', 'pending')
          .order('created_at', ascending: false)
          .limit(5),
    ]);
    // An unfinished EPS payment must not block a new purchase; only a
    // manual request waiting for review does.
    final pending = (responses[2] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((row) => row['provider'] != 'eps')
        .firstOrNull;

    return SubscriptionCatalog(
      plans: (responses[0] as List<dynamic>)
          .map((row) => SubscriptionPlan.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      channels: (responses[1] as List<dynamic>)
          .map(
            (row) => SubscriptionPaymentChannel.fromJson(
              row as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
      pendingRequest:
          pending == null ? null : SubscriptionPaymentRequest.fromJson(pending),
    );
  }

  @override
  Future<SubscriptionPaymentRequest> submitRequest({
    required SubscriptionPlan plan,
    required SubscriptionPaymentChannel channel,
    required String transactionId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Please log in to purchase a subscription.');
    }

    final response = await _client
        .from('subscription_payment_requests')
        .insert({
          'effective_owner_id': await _effectiveOwnerId(),
          'submitted_by': user.id,
          'plan_id': plan.id,
          'channel_id': channel.id,
          'plan_code': plan.code,
          'plan_title_bn': plan.titleBn,
          'amount_bdt': plan.priceBdt,
          'transaction_id': transactionId.trim(),
          'status': 'pending',
        })
        .select()
        .single();

    return SubscriptionPaymentRequest.fromJson(response);
  }

  @override
  Future<EpsCheckoutStart> startEpsCheckout(SubscriptionPlan plan) async {
    final response = await _client.functions.invoke(
      'eps_checkout',
      body: {'action': 'init', 'plan_id': plan.id, 'platform': 'android'},
    );
    final data = response.data;
    final url = data is Map ? data['redirect_url'] as String? : null;
    final mtid =
        data is Map ? data['merchant_transaction_id'] as String? : null;
    if (url == null || mtid == null) {
      throw Exception(data is Map ? data['error'] : 'EPS checkout failed');
    }
    return EpsCheckoutStart(
      redirectUrl: Uri.parse(url),
      merchantTransactionId: mtid,
    );
  }

  @override
  Future<String> epsCheckoutStatus(String merchantTransactionId) async {
    final response = await _client.functions.invoke(
      'eps_checkout',
      body: {
        'action': 'status',
        'merchant_transaction_id': merchantTransactionId,
      },
    );
    final data = response.data;
    final status = data is Map ? data['status'] as String? : null;
    if (status == null) {
      throw Exception(data is Map ? data['error'] : 'EPS status failed');
    }
    return status;
  }

  Future<String> _effectiveOwnerId() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('Please log in to view subscription plans.');
    }

    final profile = await _client
        .from('profiles')
        .select('owner_id')
        .eq('id', user.id)
        .maybeSingle();
    final ownerId = profile?['owner_id'] as String?;
    return ownerId == null || ownerId.isEmpty ? user.id : ownerId;
  }
}
