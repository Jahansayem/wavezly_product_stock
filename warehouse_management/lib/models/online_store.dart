/// The shop's online store settings (Supabase `online_stores`, server-only).
class OnlineStore {
  final String? id;
  final String userId;
  final String slug;
  final String name;
  final String? description;
  final String? phone;
  final String? address;
  final String? facebookUrl;
  final String? logoUrl;
  final String? coverUrl;
  final double deliveryInsideDhaka;
  final double deliveryOutsideDhaka;
  final bool codEnabled;
  final bool bkashEnabled;
  final bool nagadEnabled;
  final bool isLive;

  const OnlineStore({
    this.id,
    required this.userId,
    required this.slug,
    required this.name,
    this.description,
    this.phone,
    this.address,
    this.facebookUrl,
    this.logoUrl,
    this.coverUrl,
    this.deliveryInsideDhaka = 60,
    this.deliveryOutsideDhaka = 120,
    this.codEnabled = true,
    this.bkashEnabled = false,
    this.nagadEnabled = false,
    this.isLive = false,
  });

  /// Lowercase letters, digits and inner hyphens, 3–30 characters. Matches
  /// the table's check constraint.
  static final RegExp slugPattern =
      RegExp(r'^[a-z0-9][a-z0-9-]{1,28}[a-z0-9]$');

  static bool isValidSlug(String slug) => slugPattern.hasMatch(slug);

  factory OnlineStore.fromMap(Map<String, dynamic> map) => OnlineStore(
        id: map['id'] as String?,
        userId: map['user_id'] as String,
        slug: map['slug'] as String,
        name: map['name'] as String,
        description: map['description'] as String?,
        phone: map['phone'] as String?,
        address: map['address'] as String?,
        facebookUrl: map['facebook_url'] as String?,
        logoUrl: map['logo_url'] as String?,
        coverUrl: map['cover_url'] as String?,
        deliveryInsideDhaka:
            (map['delivery_inside_dhaka'] as num?)?.toDouble() ?? 60,
        deliveryOutsideDhaka:
            (map['delivery_outside_dhaka'] as num?)?.toDouble() ?? 120,
        codEnabled: map['cod_enabled'] as bool? ?? true,
        bkashEnabled: map['bkash_enabled'] as bool? ?? false,
        nagadEnabled: map['nagad_enabled'] as bool? ?? false,
        isLive: map['is_live'] as bool? ?? false,
      );

  /// Columns written on upsert (id, created_at and updated_at are set by the
  /// database).
  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'slug': slug,
        'name': name,
        'description': _blankToNull(description),
        'phone': _blankToNull(phone),
        'address': _blankToNull(address),
        'facebook_url': _blankToNull(facebookUrl),
        'logo_url': logoUrl,
        'cover_url': coverUrl,
        'delivery_inside_dhaka': deliveryInsideDhaka,
        'delivery_outside_dhaka': deliveryOutsideDhaka,
        'cod_enabled': codEnabled,
        'bkash_enabled': bkashEnabled,
        'nagad_enabled': nagadEnabled,
        'is_live': isLive,
      };

  static String? _blankToNull(String? value) {
    final v = value?.trim();
    return v == null || v.isEmpty ? null : v;
  }
}
