import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../models/offer_model.dart';
import '../../providers/customer_feed_provider.dart';
import 'offer_detail_bottom_sheet.dart';
import 'save_offer_button.dart';

class OfferCard extends StatelessWidget {
  const OfferCard({
    super.key,
    required this.offer,
    required this.onClaim,
    this.onShowQr,
    this.compact = false,
    this.isClaiming = false,
  });

  final OfferModel offer;
  final VoidCallback onClaim;
  final VoidCallback? onShowQr;
  final bool compact;
  final bool isClaiming;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expired = offer.remainingTime == Duration.zero;
    final image = offer.bannerImageUrl;
    final price = offer.hasPrice
        ? CurrencyFormatter.format(offer.finalPrice, isArabic: loc.isArabic)
        : null;
    final remaining = offer.remainingTime;
    final countdown = remaining.inDays > 0
        ? (loc.isArabic ? '${remaining.inDays} يوم' : '${remaining.inDays}d')
        : (remaining.inHours > 0
            ? (loc.isArabic ? '${remaining.inHours} ساعة' : '${remaining.inHours}h')
            : (loc.isArabic ? '${remaining.inMinutes.clamp(1, 59)} دقيقة' : '${remaining.inMinutes.clamp(1, 59)}m'));
    return Card(
      margin: compact ? EdgeInsets.zero : const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isClaiming
            ? null
            : () => OfferDetailBottomSheet.show(
                  context,
                  offer: offer,
                  onClaim: onClaim,
                  onShowQr: onShowQr ?? () {},
                ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: compact ? 105 : 166,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image == null || image.isEmpty)
                    _CategoryCover(category: offer.category)
                  else
                    Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _CategoryCover(category: offer.category),
                    ),
                  if (offer.discountBadge.isNotEmpty)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 100),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.darkSlate,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          offer.discountBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (!expired)
                    PositionedDirectional(
                      bottom: 7,
                      end: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.darkSlate,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          child: Text(
                            countdown,
                            semanticsLabel: '${loc.tr('expires_in')} $countdown',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    top: 3,
                    end: 3,
                    child: SaveOfferButton(offerId: offer.id, onCover: true),
                  ),
                ],
              ),
            ),
            Padding(
              padding:
                  EdgeInsets.fromLTRB(compact ? 9 : 14, 8, compact ? 9 : 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (offer.storeName.isNotEmpty)
                    Text(
                      offer.storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.25,
                      ),
                    ),
                  Text(
                    offer.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: (compact
                            ? theme.textTheme.titleSmall
                            : theme.textTheme.titleMedium)
                        ?.copyWith(fontWeight: FontWeight.w900, height: 1.3),
                  ),
                  if (!compact && offer.branchLocation.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      offer.branchLocation,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                  if (price != null) ...[
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(price,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w900,
                            )),
                        if (offer.savingsAmount > 0)
                          Text(
                            CurrencyFormatter.format(offer.originalPrice!,
                                isArabic: loc.isArabic),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (expired)
                    Text(
                      loc.isArabic ? 'انتهى العرض' : 'Offer expired',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    )
                  else
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: Size(0, compact ? 40 : 46),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 6),
                        tapTargetSize:
                            compact ? MaterialTapTargetSize.shrinkWrap : null,
                      ),
                      onPressed: isClaiming
                          ? null
                          : (offer.isClaimed ? onShowQr : onClaim),
                      child: isClaiming
                          ? const SizedBox.square(
                              dimension: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              offer.isClaimed
                                  ? (loc.isArabic ? 'عرض QR' : 'Show QR')
                                  : (loc.isArabic ? 'احجز العرض' : 'Claim'),
                              style: TextStyle(fontSize: compact ? 12 : 14),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCover extends StatelessWidget {
  const _CategoryCover({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final normalized = CustomerFeedProvider.normalizeCategory(category);
    final (icon, light, dark) = switch (normalized) {
      'المطاعم' => (
          Icons.restaurant_rounded,
          const Color(0xFFFFD8C5),
          const Color(0xFF653F35)
        ),
      'الملابس' => (
          Icons.checkroom_outlined,
          const Color(0xFFF8DCEB),
          const Color(0xFF563D55)
        ),
      'الترفيه' => (
          Icons.local_activity_outlined,
          const Color(0xFFE8DFF9),
          const Color(0xFF473C66)
        ),
      'الصحة' || 'الجمال' => (
          Icons.spa_outlined,
          const Color(0xFFDAEEE6),
          const Color(0xFF2D5751)
        ),
      'الإلكترونيات' => (
          Icons.devices_outlined,
          const Color(0xFFDCE8FA),
          const Color(0xFF314664)
        ),
      _ => (
          Icons.local_offer_outlined,
          const Color(0xFFF7E4C2),
          const Color(0xFF604B37)
        ),
    };
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? dark : light;
    final ink = isDark ? light : dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [fill, Color.alphaBlend(ink.withValues(alpha: .16), fill)],
        ),
      ),
      child: Center(
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ink.withValues(alpha: .10),
          ),
          child: Icon(icon, color: ink, size: 33),
        ),
      ),
    );
  }
}
