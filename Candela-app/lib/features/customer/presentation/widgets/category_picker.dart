import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_ui.dart';
import '../../providers/customer_feed_provider.dart';

class CategoryPicker extends StatefulWidget {
  const CategoryPicker({
    super.key,
    required this.selectedCategory,
    required this.onCategorySelected,
    required this.categories,
  });

  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final List<String> categories;

  @override
  State<CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends State<CategoryPicker> {
  static const _styles = <String, (IconData, String, Color)>{
    CustomerFeedProvider.allCategories: (
      Icons.grid_view_rounded,
      'All',
      AppColors.primaryAmberLight
    ),
    'المطاعم': (
      Icons.restaurant_rounded,
      'Restaurants',
      AppColors.pastelYellow
    ),
    'الترفيه': (
      Icons.local_activity_outlined,
      'Entertainment',
      AppColors.pastelPurple
    ),
    'الصحة': (
      Icons.health_and_safety_outlined,
      'Health',
      AppColors.pastelGreen
    ),
    'الملابس': (Icons.checkroom_rounded, 'Clothing', AppColors.pastelPink),
    'الإلكترونيات': (
      Icons.devices_rounded,
      'Electronics',
      AppColors.pastelBlue
    ),
    'الجمال': (Icons.spa_rounded, 'Beauty', AppColors.pastelPink),
    'الرياضة': (Icons.fitness_center_rounded, 'Sports', AppColors.pastelTeal),
    'أطفال': (Icons.toys_rounded, 'Kids', AppColors.pastelYellow),
    'سفر': (Icons.flight_takeoff_rounded, 'Travel', AppColors.pastelSkyBlue),
    'سيارات': (Icons.directions_car_rounded, 'Cars', AppColors.pastelGrey),
  };

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final categoryOrder = {
      for (final label in _styles.keys)
        if (widget.categories.contains(label)) label,
      ...widget.categories,
    };

    return LayoutBuilder(
      builder: (context, width) {
        final columns = width.maxWidth >= 650 ? 6 : 4;
        final visible = _expanded
            ? categoryOrder.toList()
            : categoryOrder.take(columns).toList();
        if (!_expanded &&
            !visible.contains(widget.selectedCategory) &&
            visible.isNotEmpty) {
          visible[visible.length - 1] = widget.selectedCategory;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                      loc.isArabic ? 'تصفّح التصنيفات' : 'Browse categories',
                      style: theme.textTheme.titleLarge),
                ),
                if (categoryOrder.length > columns)
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(_expanded
                        ? (loc.isArabic ? 'عرض أقل' : 'Show less')
                        : (loc.isArabic ? 'كل التصنيفات' : 'All categories')),
                  ),
              ],
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: 92 +
                    34 *
                        (MediaQuery.textScalerOf(context).scale(1) - 1)
                            .clamp(0, 2),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final category = visible[index];
                final (icon, title, tint) = _styles[category] ??
                    (
                      Icons.category_outlined,
                      category,
                      AppColors.primaryAmberLight
                    );
                return ActionTile(
                  icon: icon,
                  label: loc.isArabic ? category : title,
                  tint: theme.brightness == Brightness.light ? tint : null,
                  selected: widget.selectedCategory == category,
                  onTap: () => widget.onCategorySelected(category),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
