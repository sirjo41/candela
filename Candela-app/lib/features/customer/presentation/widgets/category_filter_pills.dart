import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../providers/customer_feed_provider.dart';

/// Waffarha-inspired Visual Category Icon Bar.
/// Displays colorful squircle icon tiles with labels underneath for quick category browsing.
class CategoryFilterPills extends StatelessWidget {
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;

  const CategoryFilterPills({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  ({IconData icon, Color accent, Color bgLight}) _getCategoryStyle(
      String category) {
    switch (category) {
      case 'المطاعم':
      case 'Restaurants':
        return (
          icon: Icons.restaurant_rounded,
          accent: const Color(0xFFEA580C),
          bgLight: const Color(0xFFFFEDD5),
        );
      case 'الملابس':
      case 'Shopping':
        return (
          icon: Icons.checkroom_rounded,
          accent: const Color(0xFFDB2777),
          bgLight: const Color(0xFFFCE7F3),
        );
      case 'الإلكترونيات':
        return (
          icon: Icons.devices_rounded,
          accent: const Color(0xFF2563EB),
          bgLight: const Color(0xFFDBEAFE),
        );
      case 'الجمال':
        return (
          icon: Icons.spa_rounded,
          accent: const Color(0xFF9333EA),
          bgLight: const Color(0xFFF3E8FF),
        );
      case 'الرياضة':
        return (
          icon: Icons.fitness_center_rounded,
          accent: const Color(0xFF059669),
          bgLight: const Color(0xFFD1FAE5),
        );
      case 'أطفال':
        return (
          icon: Icons.toys_rounded,
          accent: const Color(0xFF0284C7),
          bgLight: const Color(0xFFE0F2FE),
        );
      case 'سفر':
        return (
          icon: Icons.flight_takeoff_rounded,
          accent: const Color(0xFF0D9488),
          bgLight: const Color(0xFFCCFBF1),
        );
      case 'سيارات':
        return (
          icon: Icons.directions_car_rounded,
          accent: const Color(0xFFDC2626),
          bgLight: const Color(0xFFFEE2E2),
        );
      case 'الكل':
      case 'All':
      default:
        return (
          icon: Icons.local_fire_department_rounded,
          accent: AppColors.primaryAmberDark,
          bgLight: AppColors.primaryAmberLight,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: CustomerFeedProvider.categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = CustomerFeedProvider.categories[index];
          final isSelected = category == selectedCategory;
          final style = _getCategoryStyle(category);

          return GestureDetector(
            onTap: () => onCategorySelected(category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primaryAmber
                    : (isDark ? AppColors.darkSlateCard : Colors.white),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primaryAmber
                      : (isDark
                          ? AppColors.darkSlateBorder
                          : AppColors.borderGrey),
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.primaryAmber.withValues(alpha: 0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    style.icon,
                    size: 17,
                    color: isSelected
                        ? AppColors.darkSlate
                        : (isDark ? style.accent : AppColors.textSecondary),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    category,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected
                          ? AppColors.darkSlate
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
