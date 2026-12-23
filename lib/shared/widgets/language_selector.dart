import 'package:flutter/material.dart';

class LanguageSelector extends StatelessWidget {
  const LanguageSelector({
    super.key,
    required this.locale,
    required this.onChanged,
    required this.label,
  });

  final Locale locale;
  final ValueChanged<Locale> onChanged;
  final String label;

  Future<void> _showLanguages(BuildContext context) async {
    final selected = await showModalBottomSheet<Locale>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 20),
                _languageTile(
                  context,
                  value: const Locale('en'),
                  symbol: 'A',
                  name: 'English',
                ),
                const SizedBox(height: 12),
                _languageTile(
                  context,
                  value: const Locale('ml'),
                  symbol: 'അ',
                  name: 'മലയാളം',
                ),
              ],
            ),
          ),
        );
      },
    );

    if (context.mounted && selected != null) {
      onChanged(selected);
    }
  }

  Widget _languageTile(
    BuildContext context, {
    required Locale value,
    required String symbol,
    required String name,
  }) {
    final colors = Theme.of(context).colorScheme;
    final selected = locale.languageCode == value.languageCode;

    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: 0.08)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.all(12),
          leading: CircleAvatar(
            backgroundColor: colors.primary.withValues(alpha: 0.12),
            foregroundColor: colors.primary,
            child: Text(
              symbol,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: Icon(
            selected ? Icons.check_circle : Icons.radio_button_unchecked,
            color: selected ? colors.primary : colors.outline,
          ),
          onTap: () => Navigator.pop(context, value),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMalayalam = locale.languageCode == 'ml';

    return Semantics(
      button: true,
      label: '$label: ${isMalayalam ? 'മലയാളം' : 'English'}',
      onTap: () => _showLanguages(context),
      child: Material(
        color: Colors.white.withValues(alpha: 0.12),
        shape: StadiumBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: InkWell(
          excludeFromSemantics: true,
          customBorder: const StadiumBorder(),
          onTap: () => _showLanguages(context),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.language, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    isMalayalam ? 'മല' : 'EN',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.white,
                    size: 16,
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
