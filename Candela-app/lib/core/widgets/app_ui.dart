import 'package:flutter/material.dart';

class CandelaBrand extends StatelessWidget {
  const CandelaBrand({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 32 : 42,
          height: compact ? 32 : 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(compact ? 10 : 13),
            color: colors.primary,
          ),
          child: Icon(
            Icons.local_fire_department_rounded,
            color: colors.onPrimary,
            size: compact ? 19 : 24,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Candela',
          textDirection: TextDirection.ltr,
          style: (compact
                  ? theme.textTheme.titleLarge
                  : theme.textTheme.headlineSmall)
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.tint,
    this.selected,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? tint;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSelected = selected == true;
    final badge = isSelected ? colors.primary : tint ?? colors.primaryContainer;
    final badgeInk = isSelected ? colors.onPrimary : colors.onPrimaryContainer;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
          color: isSelected ? colors.primary : colors.outlineVariant),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: colors.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Ink(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: badge,
                  ),
                  child: Icon(icon, color: badgeInk, size: 19),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontSize: 12, height: 1.25),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
