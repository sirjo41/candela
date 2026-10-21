import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/offer_model.dart';

/// Modular Offer Card component formatted with percentage badges, prices in D.L, countdown timers and location
class OfferCard extends StatelessWidget {
  final OfferModel offer;
  final VoidCallback onClaim;
  final VoidCallback? onShowQr;

  const OfferCard({
    super.key,
    required this.offer,
    required this.onClaim,
    this.onShowQr,
  });

  /// Category icon helper
  IconData _getCategoryIcon(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('مطعم') || c.contains('طعام') || c.contains('وجب') || c.contains('food') || c.contains('restaurant')) {
      return Icons.restaurant_rounded;
    }
    if (c.contains('ملابس') || c.contains('أزياء') || c.contains('cloth') || c.contains('fashion')) {
      return Icons.checkroom_rounded;
    }
    if (c.contains('إلكترون') || c.contains('tech') || c.contains('device')) {
      return Icons.devices_rounded;
    }
    if (c.contains('جمال') || c.contains('عطور') || c.contains('beauty')) {
      return Icons.face_retouching_natural_rounded;
    }
    if (c.contains('رياض') || c.contains('sport') || c.contains('gym')) {
      return Icons.fitness_center_rounded;
    }
    if (c.contains('سفر') || c.contains('travel') || c.contains('flight')) {
      return Icons.flight_takeoff_rounded;
    }
    return Icons.local_offer_rounded;
  }

  /// Formats remaining duration into DD:HH:MM:SS string
  String _formatTimer(Duration duration) {
    if (duration == Duration.zero) {
      return 'Expired';
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours >= 24) {
      final days = duration.inDays;
      final remHours = hours.remainder(24);
      return '${days}d ${remHours}h remaining';
    }
    return '${hours.toString().padLeft(2, '0')}h ${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}s';
  }

  @override
  Widget build(BuildContext context) {
    final remaining = offer.remainingTime;
    final isExpired = remaining == Duration.zero;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSlateCard : AppColors.surfaceLight;
    final cardBorder = offer.isClaimed
        ? AppColors.successGreen.withValues(alpha: 0.5)
        : (isDark ? AppColors.darkSlateBorder : AppColors.borderGrey);
    final titleColor = isDark ? AppColors.darkTextPrimary : AppColors.darkSlate;
    final subtitleColor = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final dividerColor = isDark ? AppColors.darkSlateBorder : AppColors.borderGrey;
    final timerBg = isExpired
        ? AppColors.errorRed.withValues(alpha: 0.15)
        : (isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.darkSlate.withValues(alpha: 0.06));
    final timerColor = isExpired ? AppColors.errorRed : (isDark ? Colors.white70 : AppColors.darkSlate);
    final badgeBg = isDark ? AppColors.primaryAmber.withValues(alpha: 0.2) : AppColors.primaryAmber.withValues(alpha: 0.15);
    final badgeTextColor = isDark ? AppColors.primaryAmber : AppColors.darkSlate;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cardBorder,
          width: offer.isClaimed ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: offer.isClaimed ? onShowQr : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card Header Bar: Badge + Category Chip + Countdown Timer Pill
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        // Percentage Off Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.primaryAmber,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryAmber.withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            offer.discountBadge,
                            style: const TextStyle(
                              color: AppColors.darkSlate,
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        if (offer.category.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          // Category Chip (مطاعم / ملابس / إلكترونيات...)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.darkSlate.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark ? AppColors.darkSlateBorder : AppColors.borderGrey,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _getCategoryIcon(offer.category),
                                  size: 13,
                                  color: AppColors.primaryAmber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  offer.category,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white70 : AppColors.darkSlate,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),

                    // Countdown Timer Chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: timerBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 13,
                            color: timerColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimer(remaining),
                            style: TextStyle(
                              color: timerColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Main Offer Details Body
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.storeName,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: titleColor,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Branch Location
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: subtitleColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            offer.branchLocation,
                            style: TextStyle(
                              fontSize: 13,
                              color: subtitleColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (offer.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        offer.description,
                        style: TextStyle(
                          fontSize: 12,
                          color: subtitleColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

              Divider(height: 20, color: dividerColor),

              // Footer: Price Comparison in D.L & Claim / View QR Button
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Clean Discount Badge Display (e.g. "وفر حتى 20%" or "وفر حتى 10 د.ل")
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.stars_rounded, color: AppColors.copperOrange, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            offer.discountBadge,
                            style: TextStyle(
                              color: badgeTextColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Action Button (Claim Offer or View QR Code if claimed)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: offer.isClaimed
                            ? AppColors.copperOrange
                            : (isExpired ? Colors.grey : AppColors.primaryAmber),
                        foregroundColor: Colors.white,
                        elevation: offer.isClaimed ? 2 : 2,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isExpired
                          ? null
                          : (offer.isClaimed ? onShowQr : onClaim),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            offer.isClaimed
                                ? Icons.qr_code_rounded
                                : Icons.add_to_photos_rounded,
                            size: 16,
                            color: offer.isClaimed ? Colors.white : AppColors.darkSlate,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            offer.isClaimed ? 'عرض QR' : 'احجز العرض',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: offer.isClaimed ? Colors.white : AppColors.darkSlate,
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
}
