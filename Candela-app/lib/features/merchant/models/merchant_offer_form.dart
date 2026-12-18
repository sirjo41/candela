/// Form state model for launching a new merchant promotional offer/coupon
class MerchantOfferForm {
  String title;
  String description;
  String terms;
  String category;
  int? campaignId;
  String? campaignTitle;
  String discountType; // 'percentage' or 'fixed'
  double? discountValue; // percentage e.g. 20.0 or fixed amount e.g. 10.0 D.L
  double? originalPrice;
  double? discountedPrice;
  List<String> selectedBranches;
  DateTime startDate;
  DateTime endDate;
  double creationFee;
  double redemptionFee;

  MerchantOfferForm({
    this.title = '',
    this.description = '',
    this.terms = '',
    this.category = 'المطاعم',
    this.campaignId,
    this.campaignTitle,
    this.discountType = 'percentage',
    this.discountValue,
    this.originalPrice,
    this.discountedPrice,
    List<String>? selectedBranches,
    DateTime? startDate,
    DateTime? endDate,
    this.creationFee = 0,
    this.redemptionFee = 0,
  })  : selectedBranches = selectedBranches ?? [],
        startDate = startDate ?? DateTime.now(),
        endDate = endDate ?? DateTime.now().add(const Duration(days: 14));

  /// Calculate discount percentage rate if prices are provided
  int get discountPercentage {
    if (discountType == 'percentage' && discountValue != null) {
      return discountValue!.round();
    }
    if (originalPrice == null ||
        discountedPrice == null ||
        originalPrice! <= 0 ||
        discountedPrice! >= originalPrice!) {
      return 0;
    }
    final discount =
        ((originalPrice! - discountedPrice!) / originalPrice!) * 100;
    return discount.round();
  }

  /// Format badge string according to user requirement ("وفر حتى 20%" or "وفر حتى 10 د.ل")
  String get discountBadgeText {
    if (discountType == 'fixed') {
      final val = discountValue ?? savingsAmount;
      if (val <= 0) return 'عرض';
      final shown = val == val.roundToDouble()
          ? val.toStringAsFixed(0)
          : val.toStringAsFixed(2);
      return 'وفر $shown د.ل';
    }
    if (discountPercentage <= 0) return 'عرض';
    return 'وفر $discountPercentage%';
  }

  /// Calculate savings amount in D.L
  double get savingsAmount {
    if (discountType == 'fixed' && discountValue != null) {
      return discountValue!;
    }
    if (originalPrice == null || discountedPrice == null) return 0.0;
    return (originalPrice! - discountedPrice!).clamp(0, double.infinity);
  }

  Map<String, dynamic> toApiPayload() {
    final Map<String, dynamic> payload = {
      'title': title.trim(),
      'description': description.trim(),
      if (terms.trim().isNotEmpty) 'terms': terms.trim(),
      'category': category,
      'discount_type': discountType,
      'discount_value': discountValue,
      'discount_badge': discountBadgeText,
      'valid_until': endDate.toIso8601String(),
    };
    if (creationFee > 0) {
      payload['creation_fee'] = creationFee;
    }
    if (redemptionFee > 0) {
      payload['redemption_fee'] = redemptionFee;
    }
    if (selectedBranches.isNotEmpty) {
      payload['branch_location'] = selectedBranches.join('، ');
    }

    if (campaignId != null) {
      payload['campaign_id'] = campaignId;
    }

    if (originalPrice != null && originalPrice! > 0) {
      payload['original_price'] = originalPrice;
    }
    if (discountPercentage > 0) {
      payload['discount_rate'] = discountPercentage.toDouble();
    }

    return payload;
  }
}
