import '../../../core/utils/localization.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/shuttle_exception.dart';
import '../../../core/storage/trip_selection.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/trip.dart';
import '../../../shared/widgets/language_selector.dart';
import '../../../shared/widgets/journey_tab_bar.dart';
import '../../my_bookings/viewmodels/my_bookings_view_model.dart';
import '../viewmodels/trips_view_model.dart';
import '../widgets/journey_picker.dart';
import '../widgets/departure_ticket.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({
    super.key,
    this.onBook,
    this.onMyBookings,
    this.myBookings,
    this.link,
    this.visit = 0,
  });
  final VoidCallback? onMyBookings;
  final Widget? myBookings;
  final TripSelection? link;
  final int visit;

  /// Only supplied when a real booking flow is available.
  final ValueChanged<Trip>? onBook;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late final AppLifecycleListener _lifecycle;

  Timer? _boundary;
  bool _paused = false;
  int _selectedIndex = 0;
  late final TripsViewModel _model;

  void _scheduleBoundary() {
    _boundary?.cancel();
    if (!_paused && _model.routes.phase == LoadPhase.success) {
      _boundary = Timer(_model.nextScheduleChange, _model.scheduleChanged);
    }
  }

  @override
  void initState() {
    super.initState();
    _model = context.read<TripsViewModel>()..addListener(_scheduleBoundary);
    _scheduleBoundary();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _paused = false;
        _scheduleBoundary();
        if (ModalRoute.of(context)?.isCurrent == true) {
          unawaited(_model.onResume());
        }
      },
      onPause: () {
        _paused = true;
        _boundary?.cancel();
      },
    );
  }

  @override
  void didUpdateWidget(TripsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final link = widget.link;
    final visit = widget.visit;
    if (link != null && oldWidget.visit != visit) {
      _selectedIndex = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.visit == visit) unawaited(_model.openLink(link));
      });
    }
  }

  @override
  void dispose() {
    _boundary?.cancel();
    _model.removeListener(_scheduleBoundary);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasHistory = context.select(
      (TripsViewModel model) => model.canGoBack,
    );
    final hasBookingsTab = widget.myBookings != null;
    final cancellationPending = hasBookingsTab
        ? context.select((MyBookingsViewModel model) => model.pending != null)
        : false;
    return PopScope<Object?>(
      canPop: !cancellationPending && _selectedIndex == 0 && !hasHistory,
      onPopInvokedWithResult: (popped, _) {
        if (popped || !mounted || cancellationPending) return;
        if (_selectedIndex == 1) {
          setState(() => _selectedIndex = 0);
        } else if (hasHistory) {
          unawaited(_model.back());
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                children: [
                  const _JourneyBanner(),
                  if (hasBookingsTab)
                    JourneyTabBar(
                      selectedIndex: _selectedIndex,
                      tripsLabel: l10n(context).tripsTab,
                      bookingsLabel: l10n(context).myBookings,
                      onChanged: (index) {
                        if (cancellationPending) return;
                        FocusScope.of(context).unfocus();
                        setState(() => _selectedIndex = index);
                      },
                    )
                  else if (widget.onMyBookings != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: widget.onMyBookings,
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: Text(l10n(context).myBookings),
                      ),
                    ),
                  Expanded(
                    child: IndexedStack(
                      index: hasBookingsTab ? _selectedIndex : 0,
                      children: [
                        RefreshIndicator(
                          onRefresh: _model.refresh,
                          child: CustomScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              const SliverToBoxAdapter(child: JourneyPicker()),
                              _Schedule(onBook: widget.onBook),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 24),
                              ),
                            ],
                          ),
                        ),
                        if (hasBookingsTab) widget.myBookings!,
                      ],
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

class _JourneyBanner extends StatelessWidget {
  const _JourneyBanner();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final onLocaleChanged = context.watch<ValueChanged<Locale>?>();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final large = MediaQuery.textScalerOf(context).scale(16) > 22;
        return ColoredBox(
          color: colors.primary,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/ghats.webp',
                  fit: BoxFit.cover,
                  alignment: const Alignment(.67, .2),
                  cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
                      .ceil()
                      .clamp(720, 1440),
                  excludeFromSemantics: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xE612211D),
                        large
                            ? const Color(0xB312211D)
                            : const Color(0x0812211D),
                      ],
                      stops: const [.28, 1],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                'TDB',
                                style: AppTheme.heading.copyWith(
                                  fontSize: 24,
                                  color: const Color(0xFFF4D59A),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 30,
                                color: colors.secondary,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  l10n(context).board,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    height: 1.2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onLocaleChanged != null &&
                            width >= 360 &&
                            !large) ...[
                          const SizedBox(width: 8),
                          LanguageSelector(
                            locale: Localizations.localeOf(context),
                            onChanged: onLocaleChanged,
                            label: l10n(context).language,
                          ),
                        ],
                      ],
                    ),
                    if (onLocaleChanged != null && (width < 360 || large)) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: LanguageSelector(
                          locale: Localizations.localeOf(context),
                          onChanged: onLocaleChanged,
                          label: l10n(context).language,
                        ),
                      ),
                    ],
                    SizedBox(height: width > 550 ? 56 : 30),
                    Semantics(
                      header: true,
                      child: Text(
                        l10n(context).sabarimala,
                        style: AppTheme.heading.copyWith(
                          fontSize: large
                              ? (width / 14.5).clamp(21.0, 38.0)
                              : width > 550
                              ? 44
                              : width < 360
                              ? 28
                              : 34,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n(context).pilgrim,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        letterSpacing: .6,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: colors.secondary,
                  child: const SizedBox(height: 3),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Schedule extends StatelessWidget {
  const _Schedule({required this.onBook});
  final ValueChanged<Trip>? onBook;

  @override
  Widget build(BuildContext context) {
    final model = context.watch<TripsViewModel>();
    final trips = model.trips;
    final routes = model.routes;
    if (trips.phase != LoadPhase.success) {
      final failure = routes.failure ?? trips.failure;
      final busy = routes.busy || trips.busy;
      final message = switch (failure) {
        ShuttleException.offline => l10n(context).connection,
        ShuttleException.timeout => l10n(context).timeout,
        null when routes.busy => l10n(context).loadingRoutes,
        null when routes.phase == LoadPhase.empty => l10n(context).noRoutes,
        null when trips.phase == LoadPhase.refreshing => l10n(
          context,
        ).refreshing,
        null when trips.busy => l10n(context).finding,
        null => l10n(context).noDepartures,
        _ => l10n(context).scheduleError,
      };
      return SliverToBoxAdapter(
        child: Container(
          margin: const EdgeInsets.all(18),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Icon(
                  busy
                      ? Icons.directions_bus_outlined
                      : failure == null
                      ? Icons.event_busy_outlined
                      : Icons.cloud_off_outlined,
                  size: 36,
                  color: failure == null
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTheme.heading.copyWith(fontSize: 21),
                ),
                const SizedBox(height: 16),
                if (busy)
                  const LinearProgressIndicator()
                else ...[
                  Text(
                    failure != null
                        ? l10n(context).checkConnection
                        : routes.items.isEmpty
                        ? l10n(context).checkLater
                        : l10n(context).tryDate,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: failure == null ? model.refresh : model.retry,
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      failure == null
                          ? l10n(context).refresh
                          : l10n(context).retry,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: trips.items.length,
        itemBuilder: (context, index) {
          final trip = trips.items[index];
          return DepartureTicket(
            key: ValueKey(trip.id),
            trip: trip,
            availability: model.availability(trip),
            onBook: onBook == null
                ? null
                : () {
                    if (model.trips.items.contains(trip) &&
                        model.availability(trip) ==
                            TripAvailability.available) {
                      onBook!(trip);
                    }
                  },
          );
        },
      ),
    );
  }
}
