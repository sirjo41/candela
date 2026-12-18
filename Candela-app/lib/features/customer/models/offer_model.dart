/// Model representing an offer card in the Candela customer feed.
class OfferModel {
  final String id;
  final String title;
  final String storeName;
  final String branchLocation;
  final String category;
  final String discountBadge;
  final double? originalPrice;
  final double? discountedPrice;
  final double? discountRate;
  final DateTime validUntil;
  final String? storeLogoUrl;
  final String? bannerImageUrl;
  final bool isClaimed;
  final bool isActive;
  final String description;
  final String? campaignId;
  final String? couponId;
  final String? storeId;
  final String? terms;
  final String? storeAddress;
  final String? storePhone;

  OfferModel({
    required this.id,
    String? title,
    required this.storeName,
    required this.branchLocation,
    required this.category,
    required this.discountBadge,
    this.originalPrice,
    this.discountedPrice,
    this.discountRate,
    required this.validUntil,
    this.storeLogoUrl,
    this.bannerImageUrl,
    this.isClaimed = false,
    this.isActive = true,
    this.description = '',
    this.campaignId,
    this.couponId,
    this.storeId,
    this.terms,
    this.storeAddress,
    this.storePhone,
  }) : title = (title != null && title.isNotEmpty)
            ? title
            : (description.isNotEmpty ? description : storeName);

  static String formatDiscountBadge(
    dynamic rawValue, {
    dynamic discountType,
    dynamic discountValue,
  }) {
    final label = rawValue?.toString().trim() ?? '';
    if (label.isNotEmpty) return label;

    final amount = double.tryParse('$discountValue');
    if (amount == null || !amount.isFinite || amount <= 0) return '';
    final fixed = discountType == 'fixed' || discountType == 'fixed_amount';
    final display =
        amount == amount.truncateToDouble() ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);
    return fixed ? '$display د.ل' : '$display%';
  }

  double get percentageSavings {
    if (hasPrice && originalPrice! > 0) {
      return 100 * savingsAmount / originalPrice!;
    }
    final rate = discountRate;
    if (rate != null && rate.isFinite && rate > 0 && rate <= 100) return rate;

    final percent = RegExp(r'(\d+(?:\.\d+)?)\s*[%٪]').firstMatch(discountBadge);
    return double.tryParse(percent?.group(1) ?? '') ?? 0;
  }

  /// Calculates remaining time duration until expiry
  Duration get remainingTime {
    final diff = validUntil.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Whether offer has fixed numeric price
  bool get hasPrice => originalPrice != null && discountedPrice != null && originalPrice! > 0;

  /// Calculates savings amount in D.L
  double get savingsAmount {
    if (!hasPrice) return 0.0;
    return (originalPrice! - discountedPrice!).clamp(0.0, double.infinity);
  }

  /// Alias for discountedPrice (final price after discount)
  double get finalPrice => discountedPrice ?? 0.0;

  /// Copy with helper
  OfferModel copyWith({
    String? id,
    String? title,
    String? storeName,
    String? branchLocation,
    String? category,
    String? discountBadge,
    double? originalPrice,
    double? discountedPrice,
    DateTime? validUntil,
    String? storeLogoUrl,
    String? bannerImageUrl,
    bool? isClaimed,
    String? description,
  }) {
    return OfferModel(
      id: id ?? this.id,
      title: title ?? this.title,
      storeName: storeName ?? this.storeName,
      branchLocation: branchLocation ?? this.branchLocation,
      category: category ?? this.category,
      discountBadge: discountBadge ?? this.discountBadge,
      originalPrice: originalPrice ?? this.originalPrice,
      discountedPrice: discountedPrice ?? this.discountedPrice,
      discountRate: discountRate,
      validUntil: validUntil ?? this.validUntil,
      storeLogoUrl: storeLogoUrl ?? this.storeLogoUrl,
      bannerImageUrl: bannerImageUrl ?? this.bannerImageUrl,
      isClaimed: isClaimed ?? this.isClaimed,
      description: description ?? this.description,
      isActive: isActive,
      campaignId: campaignId,
      couponId: couponId,
      storeId: storeId,
      terms: terms,
      storeAddress: storeAddress,
      storePhone: storePhone,
    );
  }

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    final storeNameVal = json['store_name'] ?? json['store'] ?? '';
    final descVal = json['description'] ?? '';
    final titleVal = json['title'] ?? json['name'] ?? (descVal.toString().isNotEmpty ? descVal.toString() : storeNameVal);

    final origP = double.tryParse(json['original_price']?.toString() ?? '');
    final discP = double.tryParse(
      (json['discounted_price'] ?? json['final_price'])?.toString() ?? '',
    );

    final kind = json['discount_type'];
    final fixed = kind == 'fixed' || kind == 'fixed_amount';
    final rawRate = json['discount_rate'] ??
        (kind == 'percentage' ? json['discount_value'] : null);
    final rate = fixed ? null : double.tryParse('$rawRate');

    final rawBadge = json['discount_badge'] ?? json['discount'];
    final badgeStr = formatDiscountBadge(
      rawBadge,
      discountType: json['discount_type'],
      discountValue: json['discount_value'] ?? json['discount_rate'],
    );

    final rawValid = json['valid_until'] ?? json['expires_at'] ?? json['end_date'];
    DateTime parsedValid = DateTime.now();
    if (rawValid != null) {
      parsedValid = DateTime.tryParse(rawValid.toString()) ?? DateTime.now();
    }

    return OfferModel(
      id: json['id']?.toString() ?? '',
      title: titleVal.toString(),
      storeName: storeNameVal.toString(),
      branchLocation: json['branch_location'] ?? json['location'] ?? json['address'] ?? '',
      category: json['category'] ?? '',
      discountBadge: badgeStr,
      originalPrice: origP,
      discountedPrice: discP,
      discountRate: rate,
      validUntil: parsedValid,
      storeLogoUrl: json['store_logo_url'] ?? json['store_logo'],
      bannerImageUrl: json['banner_image_url'] ?? json['banner_image'],
      isClaimed: json['is_claimed'] ?? json['claimed'] ?? false,
      isActive: json['is_active'] ?? true,
      description: descVal.toString(),
      campaignId: json['campaign_id']?.toString(),
      couponId: json['coupon_id']?.toString(),
      storeId: json['store_id']?.toString(),
      terms: json['terms']?.toString(),
      storeAddress: json['store_address']?.toString(),
      storePhone: json['store_phone']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'store_name': storeName,
      'branch_location': branchLocation,
      'category': category,
      'discount_badge': discountBadge,
      'original_price': originalPrice,
      'discounted_price': discountedPrice,
      'discount_rate': discountRate,
      'valid_until': validUntil.toIso8601String(),
      'store_logo_url': storeLogoUrl,
      'banner_image_url': bannerImageUrl,
      'is_claimed': isClaimed,
      'description': description,
      'is_active': isActive,
      'campaign_id': campaignId,
      'coupon_id': couponId,
      'store_id': storeId,
      'terms': terms,
      'store_address': storeAddress,
      'store_phone': storePhone,
    };
  }
}
