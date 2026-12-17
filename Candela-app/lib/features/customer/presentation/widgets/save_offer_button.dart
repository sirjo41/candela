import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../providers/saved_offers_provider.dart';

class SaveOfferButton extends StatelessWidget {
  const SaveOfferButton({
    super.key,
    required this.offerId,
    this.onCover = false,
  });

  final String offerId;
  final bool onCover;

  @override
  Widget build(BuildContext context) {
    final savedOffers = context.watch<SavedOffersProvider?>();
    if (savedOffers == null || !savedOffers.isEnabled) {
      return const SizedBox.shrink();
    }
    final loc = AppLocalizations.of(context);
    final isSaved = savedOffers.isSaved(offerId);
    final label = isSaved
        ? (loc.isArabic ? 'إزالة من المفضلة' : 'Remove from saved offers')
        : (loc.isArabic ? 'حفظ العرض' : 'Save offer');
    return IconButton(
      tooltip: label,
      isSelected: isSaved,
      selectedIcon: const Icon(Icons.favorite),
      icon: const Icon(Icons.favorite_border),
      style: onCover
          ? IconButton.styleFrom(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
            )
          : null,
      onPressed: savedOffers.canToggle(offerId) && !savedOffers.isLoading
          ? () async {
              if (await savedOffers.toggle(offerId) || !context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(loc.isArabic
                    ? 'تعذر تحديث المفضلة. حاول مرة أخرى.'
                    : 'Could not update saved offers. Try again.'),
              ));
            }
          : null,
    );
  }
}
