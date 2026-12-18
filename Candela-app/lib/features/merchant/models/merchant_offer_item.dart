/// Data model representing a Merchant's Promotional Offer with exact performance analytics
class MerchantOfferItem {
  final String id;
  final String title;
  final String description;
  final String terms;
  final String category;
  final String? imageUrl;
  final double originalPrice;
  final double discountedPrice;
  final String discountBadge;
  final String status; // 'active', 'paused', 'expired'
  final int viewsCount;
  final int claimedCount;
  final int redemptionsCount;
  final double totalSalesGenerated;
  final DateTime validUntil;
  final List<String> branches;

  MerchantOfferItem({
    required this.id,
    required this.title,
    this.description = '',
    this.terms = '',
    required this.category,
    this.imageUrl,
    required this.originalPrice,
    required this.discountedPrice,
    required this.discountBadge,
    required this.status,
    required this.viewsCount,
    required this.claimedCount,
    required this.redemptionsCount,
    required this.totalSalesGenerated,
    required this.validUntil,
    this.branches = const ['فرع وسط البلد'],
  });

  /// Calculate conversion rate percentage (Redemptions / Views * 100)
  double get conversionRate {
    if (viewsCount <= 0) return 0.0;
    return ((redemptionsCount / viewsCount) * 100).clamp(0.0, 100.0);
  }

  /// Calculate savings per unit for customer in D.L
  double get customerSavings => (originalPrice - discountedPrice).clamp(0.0, double.infinity);

  MerchantOfferItem copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    double? originalPrice,
    double? discountedPrice,
    String? discountBadge,
    String? status,
    int? viewsCount,
    int? claimedCount,
    int? redemptionsCount,
    double? totalSalesGenerated,
    DateTime? validUntil,
    List<String>? branches,
  }) {
    return MerchantOfferItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      terms: terms,
      category: category ?? this.category,
      imageUrl: imageUrl,
      originalPrice: originalPrice ?? this.originalPrice,
      discountedPrice: discountedPrice ?? this.discountedPrice,
      discountBadge: discountBadge ?? this.discountBadge,
      status: status ?? this.status,
      viewsCount: viewsCount ?? this.viewsCount,
      claimedCount: claimedCount ?? this.claimedCount,
      redemptionsCount: redemptionsCount ?? this.redemptionsCount,
      totalSalesGenerated: totalSalesGenerated ?? this.totalSalesGenerated,
      validUntil: validUntil ?? this.validUntil,
      branches: branches ?? this.branches,
    );
  }

  factory MerchantOfferItem.fromJson(Map<String, dynamic> json) {
    return MerchantOfferItem(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? json['name'] ?? 'عرض ترويجي',
      description: json['description'] ?? '',
      terms: json['terms'] ?? '',
      category: json['category'] ?? 'المطاعم',
      imageUrl: json['banner_image'] as String?,
      originalPrice: (json['original_price'] as num?)?.toDouble() ?? 0.0,
      discountedPrice: double.tryParse('${json['discounted_price'] ?? json['final_price']}') ?? 0.0,
      discountBadge: json['discount_badge'] ?? 'عرض خاص',
      status: json['status']?.toString().toLowerCase() ?? 'active',
      viewsCount: json['views_count'] ?? json['views'] ?? 0,
      claimedCount: json['claimed_count'] ?? json['claims'] ?? 0,
      redemptionsCount: json['redemptions_count'] ?? json['redemptions'] ?? json['uses_count'] ?? 0,
      totalSalesGenerated: (json['total_sales'] as num?)?.toDouble() ?? 0.0,
      validUntil: json['valid_until'] != null ? DateTime.tryParse(json['valid_until'].toString()) ?? DateTime.now().add(const Duration(days: 30)) : DateTime.now().add(const Duration(days: 30)),
      branches: json['branches'] is List ? List<String>.from(json['branches']) : ['الفرع الرئيسي'],
    );
  }
}
