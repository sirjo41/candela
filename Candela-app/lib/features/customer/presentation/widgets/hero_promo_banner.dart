import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/campaign_model.dart';
import '../../models/offer_model.dart';

class HeroPromoBanner extends StatefulWidget {
  final VoidCallback? onQrPassTap;
  final List<CampaignModel> campaigns;
  final ValueChanged<CampaignModel>? onCampaignTap;
  final List<OfferModel> featuredOffers;
  final ValueChanged<OfferModel>? onOfferTap;
  final bool autoplay;

  int get slideCount =>
      1 + (campaigns.isNotEmpty ? campaigns.length : featuredOffers.length);

  const HeroPromoBanner({
    super.key,
    this.onQrPassTap,
    this.campaigns = const [],
    this.onCampaignTap,
    this.featuredOffers = const [],
    this.onOfferTap,
    this.autoplay = true,
  });

  @override
  State<HeroPromoBanner> createState() => _HeroPromoBannerState();
}

class _HeroPromoBannerState extends State<HeroPromoBanner> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _autoplayTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleAutoplay();
  }

  @override
  void didUpdateWidget(covariant HeroPromoBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slideCount != widget.slideCount ||
        oldWidget.autoplay != widget.autoplay) {
      if (_currentPage >= widget.slideCount) {
        _currentPage = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(0);
          }
        });
      }
      _scheduleAutoplay();
    }
  }

  void _scheduleAutoplay() {
    _autoplayTimer?.cancel();
    if (!widget.autoplay ||
        widget.slideCount < 2 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _autoplayTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!_pageController.hasClients ||
          _pageController.position.isScrollingNotifier.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final nextPage = (_currentPage + 1) % widget.slideCount;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoplayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.slideCount;

    return Column(
      children: [
        SizedBox(
          height: (MediaQuery.sizeOf(context).width >= 720 ? 224 : 172) +
              62 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (idx) {
              setState(() => _currentPage = idx);
              _scheduleAutoplay();
            },
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _CtaBanner(onTap: widget.onQrPassTap);
              }
              final campaignTap = widget.onCampaignTap;
              if (widget.campaigns.isNotEmpty) {
                final campaign = widget.campaigns[index - 1];
                return _PromoBanner(
                  title: campaign.title,
                  subtitle: campaign.storeName.isNotEmpty
                      ? campaign.storeName
                      : campaign.description,
                  discount: campaign.discountBadge,
                  photo: campaign.bannerImageUrl,
                  color: Color(campaign.imageColor),
                  onTap:
                      campaignTap == null ? null : () => campaignTap(campaign),
                );
              }
              final offer = widget.featuredOffers[index - 1];
              final offerTap = widget.onOfferTap;
              return _PromoBanner(
                title: offer.title,
                subtitle: offer.storeName,
                discount: offer.discountBadge,
                photo: offer.bannerImageUrl,
                color: AppColors.darkSlate,
                onTap: offerTap == null ? null : () => offerTap(offer),
              );
            },
          ),
        ),
        if (itemCount > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              itemCount,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _currentPage == index ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _currentPage == index
                      ? AppColors.copperOrange
                      : AppColors.textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CtaBanner extends StatelessWidget {
  final VoidCallback? onTap;

  const _CtaBanner({this.onTap});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: AppColors.darkBackground,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: Transform.flip(
                  flipX: loc.isArabic,
                  child: Image.asset(
                    'assets/discover/coupon-banner.webp',
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      const Color(0xF2111825),
                      const Color(0xB3111825),
                      Colors.transparent
                    ],
                    stops: const [0, 0.46, 1],
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.qr_code_scanner_rounded,
                        color: Color(0xFFFFC0A7), size: 23),
                    const SizedBox(height: 8),
                    Text(
                      loc.isArabic ? 'استخدم كوبونك' : 'Use your coupon',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                height: 1.2,
                              ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      loc.isArabic
                          ? 'امسح رمز المتجر عند الدفع'
                          : 'Scan the store code at checkout',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: Colors.white),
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

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({
    required this.title,
    required this.subtitle,
    required this.discount,
    required this.photo,
    required this.color,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String discount;
  final String? photo;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color, const Color(0xFF0F172A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
                if (photo?.isNotEmpty == true) ...[
                  Image.network(
                    photo!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                  ColoredBox(color: Colors.black.withValues(alpha: 0.60)),
                ],
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (discount.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryAmber,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            discount,
                            style: const TextStyle(
                              color: AppColors.darkSlate,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
