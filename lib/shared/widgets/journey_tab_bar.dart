import 'package:flutter/material.dart';

class JourneyTabBar extends StatelessWidget {
  const JourneyTabBar({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    required this.tripsLabel,
    required this.bookingsLabel,
  });

  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final String tripsLabel;
  final String bookingsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTab(
              context,
              index: 0,
              label: tripsLabel,
              icon: Icons.directions_bus_outlined,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _buildTab(
              context,
              index: 1,
              label: bookingsLabel,
              icon: Icons.confirmation_number_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(
    BuildContext context, {
    required int index,
    required String label,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;
    final selected = selectedIndex == index;
    final foreground = selected ? colors.onPrimary : colors.primary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: () => onChanged(index),
      child: Material(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          excludeFromSemantics: true,
          onTap: () => onChanged(index),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              alignment: Alignment.center,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Icon(icon, size: 20, color: foreground),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
