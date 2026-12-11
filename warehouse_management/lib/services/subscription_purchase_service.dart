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

class SubscriptionPurchaseService implements SubscriptionPurchaseGateway {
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
          .limit(1)
          .maybeSingle(),
    ]);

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
      pendingRequest: responses[2] == null
          ? null
          : SubscriptionPaymentRequest.fromJson(
              responses[2] as Map<String, dynamic>,
            ),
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
