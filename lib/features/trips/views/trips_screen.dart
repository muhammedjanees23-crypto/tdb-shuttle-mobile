import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/errors/shuttle_exception.dart';
import '../../../core/storage/trip_selection.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/trip.dart';
import '../viewmodels/trips_view_model.dart';
import '../widgets/journey_picker.dart';
import '../widgets/departure_ticket.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({
    super.key,
    this.onBook,
    this.onMyBookings,
    this.link,
    this.visit = 0,
  });
  final VoidCallback? onMyBookings;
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
    return PopScope<Object?>(
      canPop: !hasHistory,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && mounted) unawaited(_model.back());
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: RefreshIndicator(
                onRefresh: context.read<TripsViewModel>().refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: _JourneyBanner()),
                    if (widget.onMyBookings != null)
                      SliverToBoxAdapter(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: TextButton.icon(
                              onPressed: widget.onMyBookings,
                              icon: const Icon(
                                Icons.confirmation_number_outlined,
                              ),
                              label: const Text('My Bookings'),
                            ),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: JourneyPicker()),
                    _Schedule(onBook: widget.onBook),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ),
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
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        Flexible(
                          child: Text(
                            'Travancore\nDevaswom Board',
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
                    SizedBox(height: width > 550 ? 56 : 30),
                    Semantics(
                      header: true,
                      child: Text(
                        'Sabarimala',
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
                    const Text(
                      'Pilgrim Shuttle',
                      style: TextStyle(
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
        ShuttleException.offline => 'Connection unavailable.',
        ShuttleException.timeout => 'The request timed out.',
        null when routes.busy => 'Loading shuttle routes...',
        null when routes.phase == LoadPhase.empty =>
          'No shuttle routes available.',
        null when trips.phase == LoadPhase.refreshing =>
          'Refreshing departures...',
        null when trips.busy => 'Finding departures...',
        null => 'No departures on this date.',
        _ => 'Unable to load the schedule.',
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
                        ? 'Check your connection and try again.'
                        : routes.items.isEmpty
                        ? 'Check again later.'
                        : 'Try another date or route.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: failure == null ? model.refresh : model.retry,
                    icon: const Icon(Icons.refresh),
                    label: Text(failure == null ? 'Refresh' : 'Retry'),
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
