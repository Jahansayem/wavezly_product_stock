/// One row of the Supabase `partner_services` table: a service shown on the
/// বাড়তি আয় (Extra Income) tab.
class PartnerService {
  const PartnerService({
    required this.id,
    required this.title,
    this.description = '',
    this.icon = 'storefront',
    this.url,
    this.sortOrder = 0,
  });

  final String id;
  final String title;
  final String description;

  /// Material icon key, mapped to an [IconData] by the screen.
  final String icon;

  /// Partner page; null or blank means the service is not live yet.
  final String? url;
  final int sortOrder;

  bool get isComingSoon => url == null || url!.trim().isEmpty;

  factory PartnerService.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'] as String?;
    return PartnerService(
      id: json['id']?.toString() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      description: (json['description'] as String?)?.trim() ?? '',
      icon: (json['icon'] as String?)?.trim().isNotEmpty == true
          ? (json['icon'] as String).trim()
          : 'storefront',
      url: rawUrl?.trim().isEmpty == true ? null : rawUrl?.trim(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'icon': icon,
        'url': url,
        'sort_order': sortOrder,
      };

  /// Shown when the table cannot be read and nothing is cached yet: the same
  /// four rows the migration seeds.
  static const List<PartnerService> defaults = [
    PartnerService(
      id: 'default-import',
      title: 'বিদেশ থেকে কম দামে পণ্য আনুন',
      description: 'সরাসরি পাইকারি দরে মানসম্মত পণ্য অর্ডার করুন',
      icon: 'local_shipping',
      sortOrder: 10,
    ),
    PartnerService(
      id: 'default-resell',
      title: 'বিনা পুঁজিতে প্রোডাক্ট বিক্রি করুন, কমিশন উপার্জন করুন',
      description: 'ক্রেতার অর্ডারে ঘরে বসেই নিশ্চিত কমিশন পান',
      sortOrder: 20,
    ),
    PartnerService(
      id: 'default-recharge',
      title: 'মোবাইল রিচার্জ ও বিল পেমেন্ট',
      description: 'সব অপারেটরে রিচার্জ ও বিদ্যুৎ-গ্যাস বিল পরিশোধ করুন',
      icon: 'bolt',
      sortOrder: 30,
    ),
    PartnerService(
      id: 'default-doctor',
      title: 'ডাক্তার দেখাতে এপয়েন্টমেন্ট নিন',
      description: 'অভিজ্ঞ ডাক্তারের সাথে অনলাইনে বা সরাসরি সিরিয়াল দিন',
      icon: 'medical_services',
      sortOrder: 40,
    ),
  ];
}
