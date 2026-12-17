import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/offer_model.dart';
import '../../providers/customer_feed_provider.dart';
import 'save_offer_button.dart';

/// Deal details and redemption actions.
/// Shows full deal cover, discount ribbon, price & savings breakdown,
/// branch info, 3-step redemption guide, and instant Claim / Show QR CTA.
class OfferDetailBottomSheet extends StatefulWidget {
  final OfferModel offer;
  final VoidCallback onClaim;
  final VoidCallback onShowQr;
  final bool isUnavailable;

  const OfferDetailBottomSheet({
    super.key,
    required this.offer,
    required this.onClaim,
    required this.onShowQr,
    this.isUnavailable = false,
  });

  static void show(
    BuildContext context, {
    required OfferModel offer,
    required VoidCallback onClaim,
    required VoidCallback onShowQr,
  }) {
    final feed = context.read<CustomerFeedProvider?>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        if (feed == null) {
          return OfferDetailBottomSheet(
            offer: offer,
            onClaim: onClaim,
            onShowQr: onShowQr,
          );
        }
        return ListenableBuilder(
          listenable: feed,
          builder: (_, __) {
            final current = feed.activeOffer(offer.id);
            return OfferDetailBottomSheet(
              offer: current ?? offer,
              isUnavailable: current == null,
              onClaim: onClaim,
              onShowQr: onShowQr,
            );
          },
        );
      },
    );
  }

  @override
  State<OfferDetailBottomSheet> createState() => _OfferDetailBottomSheetState();
}

class _OfferDetailBottomSheetState extends State<OfferDetailBottomSheet>
    with SingleTickerProviderStateMixin {
  late final _tabController = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<Color> _coverGradient(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('مطعم') || c.contains('restaurant') || c.contains('cafe')) {
      return const [Color(0xFFEA580C), Color(0xFF9A3412)];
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

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final offer = widget.offer;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExpired = offer.remainingTime == Duration.zero;
    final isUnavailable = widget.isUnavailable || !offer.isActive;
    final bgColor = isDark ? AppColors.darkSlateCard : Colors.white;
    final textPrimary = isDark ? Colors.white : AppColors.darkSlate;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardSurface =
        isDark ? AppColors.darkSlateSurface : AppColors.scaffoldBackground;
    final gradient = _coverGradient(offer.category);

    return Directionality(
      textDirection: loc.textDirection,
      child: DraggableScrollableSheet(
        initialChildSize: 0.84,
        minChildSize: 0.55,
        maxChildSize: 0.94,
        builder: (ctx, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border:
                  isDark ? Border.all(color: AppColors.darkSlateBorder) : null,
            ),
            child: Column(
              children: [
                // Top Cover Header with Banner Image or Gradient
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(28)),
                      child: SizedBox(
                        height: (MediaQuery.sizeOf(context).height * 0.24)
                            .clamp(75.0, 190.0),
                        width: double.infinity,
                        child: offer.bannerImageUrl != null &&
                                offer.bannerImageUrl!.isNotEmpty
                            ? Image.network(
                                offer.bannerImageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildFallbackCover(gradient),
                              )
                            : _buildFallbackCover(gradient),
                      ),
                    ),
                    // Dark overlay gradient for legibility
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28)),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.25),
                              Colors.black.withValues(alpha: 0.7),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Drag handle
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white54,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    // Close Button
                    Positioned(
                      top: 14,
                      left: 16,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.black45,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white, size: 20),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                    // Discount ribbon
                    if (offer.discountBadge.isNotEmpty) Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primaryAmber,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Text(
                          offer.discountBadge,
                          style: const TextStyle(
                            color: AppColors.darkSlate,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    // Store Name & Category over Cover Bottom
                    Positioned(
                      bottom: 16,
                      right: 16,
                      left: 16,
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primaryAmber,
                            child: Text(
                              offer.storeName.isNotEmpty
                                  ? offer.storeName[0].toUpperCase()
                                  : 'C',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                                color: AppColors.darkSlate,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  offer.storeName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_rounded,
                                        color: AppColors.primaryAmber,
                                        size: 14),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        offer.branchLocation,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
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
                          if (offer.category.isNotEmpty)
                            Container(
                              constraints: const BoxConstraints(
                                maxWidth: 105,
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                offer.category,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (!widget.isUnavailable)
                            SaveOfferButton(offerId: offer.id, onCover: true),
                        ],
                      ),
                    ),
                  ],
                ),

                TabBar(
                  controller: _tabController,
                  labelColor:
                      isDark ? AppColors.primaryAmber : AppColors.darkSlate,
                  unselectedLabelColor: textSecondary,
                  indicatorColor: AppColors.primaryAmber,
                  onTap: (index) {
                    setState(() {});
                    if (scrollController.hasClients) scrollController.jumpTo(0);
                  },
                  tabs: [
                    Tab(text: loc.isArabic ? 'التفاصيل' : 'Details'),
                    Tab(text: loc.isArabic ? 'الشروط' : 'Terms'),
                    Tab(text: loc.isArabic ? 'معلومات المتجر' : 'Store'),
                  ],
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (_tabController.index == 1)
                        ..._buildTerms(context, offer, textPrimary)
                      else if (_tabController.index == 2)
                        ..._buildStore(context, offer, textPrimary)
                      else ...[
                        // Deal Title
                        Text(
                          offer.title,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Description
                        if (offer.description.isNotEmpty)
                          Text(
                            offer.description,
                            style: TextStyle(
                              fontSize: 14,
                              color: textSecondary,
                              height: 1.6,
                            ),
                          ),
                        const SizedBox(height: 18),

                        // Waffarha Price Comparison & Savings Box
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardSurface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkSlateBorder
                                  : AppColors.borderGrey,
                            ),
                          ),
                          child: offer.hasPrice
                              ? Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          loc.isArabic
                                              ? 'السعر بعد الخصم'
                                              : 'Deal Price',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.baseline,
                                          textBaseline: TextBaseline.alphabetic,
                                          children: [
                                            Text(
                                              '${offer.finalPrice.toStringAsFixed(0)} د.ل',
                                              style: const TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.successGreen,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${offer.originalPrice!.toStringAsFixed(0)} د.ل',
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: textSecondary,
                                                decoration:
                                                    TextDecoration.lineThrough,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.successGreen
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          12,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            loc.isArabic ? 'توفر' : 'You Save',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.successGreen,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            '${offer.savingsAmount.toStringAsFixed(0)} د.ل',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.successGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    const Icon(
                                      Icons.local_offer_rounded,
                                      color: AppColors.primaryAmber,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            offer.discountBadge,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              color: textPrimary,
                                            ),
                                          ),
                                          Text(
                                            loc.isArabic
                                                ? 'حجز مجاني للكوبون — ادفع في المتجر بعد الخصم'
                                                : 'Free coupon reservation — pay discounted price in store',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 20),

                        // Waffarha 3-Step "How to Use" Guide
                        Text(
                          loc.isArabic
                              ? 'كيف تستفيد من العرض؟'
                              : 'How to use this deal',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildStep(
                          num: '1',
                          title: loc.isArabic
                              ? 'احجز الكوبون مجاناً وأضفه لمحفظتك'
                              : 'Claim the coupon for free into your wallet',
                          textPrimary: textPrimary,
                        ),
                        _buildStep(
                          num: '2',
                          title: loc.isArabic
                              ? 'توجه إلى فرع المتجر (${offer.branchLocation})'
                              : 'Visit the branch (${offer.branchLocation})',
                          textPrimary: textPrimary,
                        ),
                        _buildStep(
                          num: '3',
                          title: loc.isArabic
                              ? 'اعرض رمز الـ QR للكاشير واحصل على الخصم ونقاط الولاء'
                              : 'Show your dynamic QR code at checkout & earn points',
                          textPrimary: textPrimary,
                        ),
                      ],
                    ],
                  ),
                ),

                // Sticky Bottom CTA Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  decoration: BoxDecoration(
                    color: bgColor,
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? AppColors.darkSlateBorder
                            : AppColors.borderGrey,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: offer.isClaimed
                              ? AppColors.copperOrange
                              : (isExpired
                                  ? Colors.grey
                                  : AppColors.primaryAmber),
                          foregroundColor: offer.isClaimed
                              ? Colors.white
                              : AppColors.darkSlate,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 2,
                        ),
                        onPressed: isUnavailable || isExpired
                            ? null
                            : () {
                                Navigator.pop(context);
                                if (offer.isClaimed) {
                                  widget.onShowQr();
                                } else {
                                  widget.onClaim();
                                }
                              },
                        icon: Icon(
                          offer.isClaimed
                              ? Icons.qr_code_rounded
                              : Icons.confirmation_number_rounded,
                          size: 20,
                        ),
                        label: Text(
                          isUnavailable
                              ? (loc.isArabic
                                  ? 'العرض غير متاح'
                                  : 'Offer unavailable')
                              : isExpired
                                  ? (loc.isArabic
                                      ? 'انتهى العرض'
                                      : 'Offer Expired')
                                  : offer.isClaimed
                                      ? (loc.isArabic
                                          ? 'عرض رمز QR'
                                          : 'Show QR Code')
                                      : (loc.isArabic
                                          ? 'احجز العرض مجاناً'
                                          : 'Claim Deal'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildTerms(
    BuildContext context,
    OfferModel offer,
    Color color,
  ) {
    final loc = AppLocalizations.of(context);
    final terms = offer.terms?.trim();
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(offer.validUntil.toLocal());
    return [
      Text(
        terms?.isNotEmpty == true
            ? terms!
            : (loc.isArabic
                ? 'راجع تفاصيل العرض لمعرفة شروطه.'
                : 'See the offer details for any conditions.'),
        style: TextStyle(color: color, height: 1.55),
      ),
      const SizedBox(height: 18),
      _buildInformationRow(
        Icons.event_outlined,
        loc.isArabic ? 'صالح حتى $date' : 'Valid until $date',
        color,
      ),
    ];
  }

  List<Widget> _buildStore(
    BuildContext context,
    OfferModel offer,
    Color color,
  ) {
    final location = offer.branchLocation.trim();
    final address = offer.storeAddress?.trim() ?? '';
    return [
      Text(
        offer.storeName,
        style: TextStyle(
          color: color,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 12),
      if (location.isNotEmpty)
        _buildInformationRow(Icons.storefront_outlined, location, color),
      if (address.isNotEmpty && address != location)
        _buildInformationRow(Icons.location_on_outlined, address, color),
      if (offer.storePhone?.isNotEmpty == true)
        _buildInformationRow(Icons.call_outlined, offer.storePhone!, color),
    ];
  }

  Widget _buildInformationRow(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackCover(List<Color> colors) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.local_offer_rounded,
          size: 72,
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
    );
  }

  Widget _buildStep({
    required String num,
    required String title,
    required Color textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: AppColors.primaryAmber,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                num,
                style: const TextStyle(
                  color: AppColors.darkSlate,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                color: textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
