import '../../../core/utils/localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/shuttle_route.dart';
import '../viewmodels/trips_view_model.dart';

class JourneyPicker extends StatelessWidget {
  const JourneyPicker({super.key});

  Future<void> _choose(
    BuildContext context,
    List<ShuttleRoute> routes,
    String? id,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                l10n(context).chooseRoute,
                style: AppTheme.heading.copyWith(fontSize: 24),
              ),
            ),
            for (final r in routes)
              ListTile(
                selected: r.id == id,
                title: Text(
                  l10n(context).routeTo(
                    place(context, r.origin),
                    place(context, r.destination),
                  ),
                ),
                leading: const Icon(Icons.directions_bus_outlined),
                trailing: r.id == id ? const Icon(Icons.check_circle) : null,
                onTap: () => Navigator.pop(context, r.id),
              ),
          ],
        ),
      ),
    );
    if (context.mounted && choice != null) {
      await context.read<TripsViewModel>().selectRoute(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (routes, id, dates, day, busy) = context.select(
      (TripsViewModel m) => (
        m.routes.items,
        m.selectedRouteId,
        m.serviceDates,
        m.selectedDate,
        m.trips.busy,
      ),
    );
    if (routes.isEmpty) return const SizedBox.shrink();
    final route = routes.firstWhere((r) => r.id == id);
    final model = context.read<TripsViewModel>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: AppTheme.line),
            ),
            child: Semantics(
              button: true,
              onTap: () => _choose(context, routes, id),
              label: l10n(context).changeRoute(
                place(context, route.origin),
                place(context, route.destination),
              ),
              child: InkWell(
                excludeFromSemantics: true,
                borderRadius: BorderRadius.circular(18),
                onTap: () => _choose(context, routes, id),
                child: ExcludeSemantics(child: _RoutePath(route: route)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                l10n(context).travelDate,
                style: AppTheme.heading.copyWith(fontSize: 21),
              ),
              Text(
                DateFormat.yMMMM(localeOf(context)).format(day),
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final date in dates)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _DayTile(
                    date: date,
                    selected: date == day,
                    today: date == dates.first,
                    onTap: () => model.selectDate(date),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n(context).departures,
                        style: AppTheme.heading.copyWith(fontSize: 24),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n(context).scheduleDate(
                        DateFormat.MMMd(localeOf(context)).format(day),
                      ),
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n(context).refreshDepartures,
                onPressed: busy ? null : model.refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoutePath extends StatelessWidget {
  const _RoutePath({required this.route});
  final ShuttleRoute route;
  @override
  Widget build(BuildContext context) {
    Widget stop(String label, String name) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.muted,
            fontWeight: FontWeight.w600,
            fontSize: 12,
            letterSpacing: 1.1,
          ),
        ),
        Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        final compact =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(300);
        final from = stop(l10n(context).from, place(context, route.origin));
        final to = stop(l10n(context).to, place(context, route.destination));
        final connector = Flex(
          direction: compact ? Axis.vertical : Axis.horizontal,
          children: [
            const Icon(Icons.radio_button_checked, size: 15),
            Expanded(
              child: Container(
                width: compact ? 2 : null,
                height: compact ? null : 2,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const Icon(Icons.location_on, size: 19),
          ],
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              if (compact) ...[
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(68),
                  child: connector,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [from, const SizedBox(height: 10), to],
                  ),
                ),
              ] else ...[
                Expanded(flex: 3, child: from),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: connector,
                  ),
                ),
                Expanded(flex: 3, child: to),
              ],
              const SizedBox(width: 8),
              const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFF5EFE1),
                ),
                child: Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DayTile extends StatefulWidget {
  const _DayTile({
    required this.date,
    required this.selected,
    required this.today,
    required this.onTap,
  });
  final DateTime date;
  final bool selected;
  final bool today;
  final VoidCallback onTap;
  @override
  State<_DayTile> createState() => _DayTileState();
}

class _DayTileState extends State<_DayTile> {
  @override
  void initState() {
    super.initState();
    _revealSelection();
  }

  @override
  void didUpdateWidget(_DayTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected || oldWidget.date != widget.date) {
      _revealSelection();
    }
  }

  void _revealSelection() {
    if (!widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.selected) return;
      Scrollable.of(
        context,
      ).position.ensureVisible(context.findRenderObject()!, alignment: .5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final _DayTile(:date, :selected, :today, :onTap) = widget;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      onTap: onTap,
      selected: selected,
      label: DateFormat.yMMMMEEEEd(localeOf(context)).format(date),
      child: Material(
        color: selected ? colors.primary : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? colors.primary : AppTheme.line),
        ),
        child: InkWell(
          excludeFromSemantics: true,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: 60, minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
              child: Column(
                children: [
                  Text(
                    today
                        ? l10n(context).today
                        : DateFormat.E(localeOf(context)).format(date),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppTheme.muted,
                    ),
                  ),
                  Text(
                    DateFormat.d(localeOf(context)).format(date),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                      color: selected ? Colors.white : colors.onSurface,
                    ),
                  ),
                  Container(
                    height: 3,
                    width: 16,
                    color: selected ? colors.secondary : Colors.transparent,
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
