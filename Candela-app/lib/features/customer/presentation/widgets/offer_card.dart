import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/offer_model.dart';
import 'offer_detail_bottom_sheet.dart';

/// Waffarha-inspired E-Voucher Offer Card.
/// Features a visual cover header with floating discount ribbon, countdown timer,
/// store badge, clear deal title, price comparison (original vs discounted in D.L),
/// and Claim / View QR action button.
class OfferCard extends StatelessWidget {
  final OfferModel offer;
  final VoidCallback onClaim;
  final VoidCallback? onShowQr;
  final bool compact;
  final bool isClaiming;

  const OfferCard({
    super.key,
    required this.offer,
    required this.onClaim,
    this.onShowQr,
    this.compact = false,
    this.isClaiming = false,
  });

  IconData _getCategoryIcon(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('مطعم') ||
        c.contains('طعام') ||
        c.contains('وجب') ||
        c.contains('food') ||
        c.contains('restaurant') ||
        c.contains('cafe')) {
      return Icons.restaurant_rounded;
    }
    if (c.contains('ملابس') ||
        c.contains('أزياء') ||
        c.contains('cloth') ||
        c.contains('fashion') ||
        c.contains('shopping')) {
      return Icons.checkroom_rounded;
    }
    if (c.contains('إلكترون') || c.contains('tech') || c.contains('device')) {
      return Icons.devices_rounded;
    }
    if (c.contains('جمال') || c.contains('عطور') || c.contains('beauty')) {
      return Icons.spa_rounded;
    }
    if (c.contains('رياض') || c.contains('sport') || c.contains('gym')) {
      return Icons.fitness_center_rounded;
    }
    if (c.contains('سفر') || c.contains('travel') || c.contains('flight')) {
      return Icons.flight_takeoff_rounded;
    }
    return Icons.local_offer_rounded;
  }

  List<Color> _getCoverGradient(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('مطعم') || c.contains('restaurant') || c.contains('cafe')) {
      return const [Color(0xFFEA580C), Color(0xFF7C2D12)];
    }
    if (c.contains('ملابس') || c.contains('shopping')) {
      return const [Color(0xFFDB2777), Color(0xFF831843)];
    }
    if (c.contains('إلكترون') || c.contains('tech')) {
      return const [Color(0xFF2563EB), Color(0xFF1E3A8A)];
    }
    if (c.contains('جمال') || c.contains('beauty')) {
      return const [Color(0xFF9333EA), Color(0xFF581C87)];
    }
    if (c.contains('رياض') || c.contains('sport')) {
      return const [Color(0xFF059669), Color(0xFF064E3B)];
    }
    return const [Color(0xFF1E3A8A), Color(0xFF0F172A)];
  }

  String _formatTimer(Duration duration) {
    if (duration == Duration.zero) return 'منتهي';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours >= 24) {
      final days = duration.inDays;
      final remHours = hours.remainder(24);
      return '$daysي $remHoursس';
    }
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final remaining = offer.remainingTime;
    final isExpired = remaining == Duration.zero;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSlateCard : AppColors.surfaceLight;
    final cardBorder = offer.isClaimed
        ? AppColors.successGreen.withValues(alpha: 0.6)
        : (isDark ? AppColors.darkSlateBorder : AppColors.borderGrey);
    final titleColor = isDark ? AppColors.darkTextPrimary : AppColors.darkSlate;
    final subtitleColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final dividerColor =
        isDark ? AppColors.darkSlateBorder : AppColors.borderGrey;
    final coverColors = _getCoverGradient(offer.category);

    return Container(
      margin: compact ? EdgeInsets.zero : const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cardBorder,
          width: offer.isClaimed ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isClaiming
              ? null
              : () {
                  OfferDetailBottomSheet.show(
                    context,
                    offer: offer,
                    onClaim: onClaim,
                    onShowQr: onShowQr ?? () {},
                  );
                },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Waffarha Visual Cover Header
              Stack(
                children: [
                  ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(19)),
                    child: SizedBox(
                      height: compact ? 105 : 132,
                      width: double.infinity,
                      child: offer.bannerImageUrl != null &&
                              offer.bannerImageUrl!.isNotEmpty
                          ? Image.network(
                              offer.bannerImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _buildGradientCover(coverColors),
                            )
                          : _buildGradientCover(coverColors),
                    ),
                  ),
                  // Subtle bottom scrim
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(19)),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.65),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Top-Right Discount Ribbon
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: offer.isClaimed
                            ? AppColors.successGreen
                            : AppColors.primaryAmber,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Text(
                        offer.discountBadge,
                        style: TextStyle(
                          color: offer.isClaimed
                              ? Colors.white
                              : AppColors.darkSlate,
                          fontWeight: FontWeight.w900,
                          fontSize: compact ? 11 : 12,
                        ),
                      ),
                    ),
                  ),
                  // Top-Left Countdown Timer Pill
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isExpired
                            ? AppColors.errorRed.withValues(alpha: 0.9)
                            : Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined,
                              size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimer(remaining),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Bottom-Right Store Avatar & Name Pill
                  Positioned(
                    bottom: 10,
                    right: 10,
                    left: 10,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: AppColors.primaryAmber,
                          child: Text(
                            offer.storeName.isNotEmpty
                                ? offer.storeName[0].toUpperCase()
                                : 'C',
                            style: const TextStyle(
                              color: AppColors.darkSlate,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            offer.storeName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              shadows: [
                                Shadow(color: Colors.black54, blurRadius: 4)
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (offer.category.isNotEmpty && !compact)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_getCategoryIcon(offer.category),
                                    size: 11, color: Colors.white),
                                const SizedBox(width: 4),
                                Text(
                                  offer.category,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),

              // 2. Deal Title & Location
              Padding(
                padding: EdgeInsets.fromLTRB(14, compact ? 10 : 12, 14, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      style: TextStyle(
                        fontSize: compact ? 14 : 16,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                        height: 1.25,
                      ),
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 14, color: subtitleColor),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            offer.branchLocation,
                            style: TextStyle(
                              fontSize: 12,
                              color: subtitleColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Divider(height: 14, color: dividerColor),

              // 3. Waffarha Price Comparison & Action CTA Footer
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Price Comparison or Instant Discount Callout
                    Expanded(
                      child: offer.hasPrice
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      '${offer.finalPrice.toStringAsFixed(0)} د.ل',
                                      style: const TextStyle(
                                        color: AppColors.successGreen,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 17,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${offer.originalPrice!.toStringAsFixed(0)} د.ل',
                                      style: TextStyle(
                                        color: subtitleColor,
                                        fontSize: 12,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  'وفر ${offer.savingsAmount.toStringAsFixed(0)} د.ل',
                                  style: const TextStyle(
                                    color: AppColors.copperOrange,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                const Icon(Icons.verified_rounded,
                                    color: AppColors.primaryAmber, size: 16),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    offer.isClaimed
                                        ? 'جاهز للاستخدام'
                                        : 'حجز مجاني فوري',
                                    style: TextStyle(
                                      color: offer.isClaimed
                                          ? AppColors.successGreen
                                          : subtitleColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                    ),

                    const SizedBox(width: 8),

                    // Action Button
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: offer.isClaimed
                            ? AppColors.copperOrange
                            : (isExpired
                                ? Colors.grey
                                : AppColors.primaryAmber),
                        foregroundColor: Colors.white,
                        elevation: 1,
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 10 : 14,
                          vertical: compact ? 7 : 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isExpired || isClaiming
                          ? null
                          : (offer.isClaimed ? onShowQr : onClaim),
                      child: isClaiming
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  offer.isClaimed
                                      ? Icons.qr_code_rounded
                                      : Icons.confirmation_number_rounded,
                                  size: 15,
                                  color: offer.isClaimed
                                      ? Colors.white
                                      : AppColors.darkSlate,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  offer.isClaimed
                                      ? (loc.isArabic ? 'عرض QR' : 'Show QR')
                                      : (loc.isArabic ? 'احجز العرض' : 'Claim'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: compact ? 11.5 : 12.5,
                                    color: offer.isClaimed
                                        ? Colors.white
                                        : AppColors.darkSlate,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGradientCover(List<Color> colors) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: -18,
            bottom: -18,
            child: Icon(
              _getCategoryIcon(offer.category),
              size: 110,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}
