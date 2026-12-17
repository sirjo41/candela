import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../providers/customer_feed_provider.dart';

class CategoryFilterPills extends StatelessWidget {
  const CategoryFilterPills({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
    this.categories = CustomerFeedProvider.categories,
  });

  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final List<String> categories;

  static const _styles = <String, (IconData, String)>{
    CustomerFeedProvider.allCategories: (Icons.grid_view_rounded, 'All'),
    'المطاعم': (Icons.restaurant_rounded, 'Restaurants'),
    'الملابس': (Icons.checkroom_rounded, 'Clothing'),
    'الإلكترونيات': (Icons.devices_rounded, 'Electronics'),
    'الجمال': (Icons.spa_rounded, 'Beauty'),
    'الرياضة': (Icons.fitness_center_rounded, 'Sports'),
    'أطفال': (Icons.toys_rounded, 'Kids'),
    'سفر': (Icons.flight_takeoff_rounded, 'Travel'),
    'الترفيه': (Icons.local_activity_outlined, 'Entertainment'),
    'الصحة': (Icons.health_and_safety_outlined, 'Health'),
    'سيارات': (Icons.directions_car_rounded, 'Cars'),
  };

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final isSelected = category == selectedCategory;
          final (icon, englishLabel) =
              _styles[category] ?? (Icons.category_outlined, category);
          final color = isSelected
              ? AppColors.darkSlate
              : isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.textPrimary;

          return Center(
            child: ChoiceChip(
              selected: isSelected,
              showCheckmark: false,
              shape: const StadiumBorder(),
              avatar: Icon(icon, size: 17, color: color),
              label: Text(loc.isArabic ? category : englishLabel),
              labelStyle: TextStyle(
                color: color,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
              backgroundColor: isDark ? AppColors.darkSlateCard : Colors.white,
              selectedColor: AppColors.primaryAmber,
              side: BorderSide(
                color: isSelected
                    ? AppColors.primaryAmber
                    : isDark
                        ? AppColors.darkSlateBorder
                        : AppColors.borderGrey,
              ),
              onSelected: (select) => onCategorySelected(
                select ? category : CustomerFeedProvider.allCategories,
              ),
            ),
          );
        },
      ),
    );
  }
}
