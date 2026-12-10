/// Online shop (অনলাইন শপ) settings.
///
/// The store URL is a placeholder until the online store backend exists:
/// `https://<slug>.<kOnlineStoreDomain>`, with the slug built from the shop
/// name. Change the domain here when the real one is decided.
const String kOnlineStoreDomain = 'halkhata.shop';

/// Builds the store slug from the shop name: lowercase ASCII letters and
/// digits only. A name with no ASCII letters (a Bangla name, say) falls
/// back to the first 8 characters of the user id.
String onlineStoreSlug(String? shopName, String? userId) {
  final slug =
      (shopName ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  if (slug.isNotEmpty) return slug;
  final id = (userId ?? '').replaceAll('-', '').toLowerCase();
  return id.isEmpty
      ? 'mystore'
      : 'shop${id.substring(0, id.length < 8 ? id.length : 8)}';
}

String onlineStoreUrl(String? shopName, String? userId) =>
    'https://${onlineStoreSlug(shopName, userId)}.$kOnlineStoreDomain';

/// Store address without the scheme, for display.
String onlineStoreHost(String? shopName, String? userId) =>
    '${onlineStoreSlug(shopName, userId)}.$kOnlineStoreDomain';

/// Address of a saved store from its slug.
String onlineStoreUrlForSlug(String slug) => 'https://$slug.$kOnlineStoreDomain';
