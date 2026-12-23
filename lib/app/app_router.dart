import '../core/utils/localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/storage/trip_selection.dart';
import '../core/utils/ist_time.dart';
import '../features/booking/viewmodels/booking_view_model.dart';
import '../features/booking/views/booking_screen.dart';
import '../features/my_bookings/viewmodels/my_bookings_view_model.dart';
import '../features/my_bookings/views/my_bookings_screen.dart';
import '../features/trips/viewmodels/trips_view_model.dart';
import '../features/trips/views/trips_screen.dart';
import '../models/booking_result.dart';
import '../models/shuttle_route.dart';
import '../models/trip.dart';
import '../repositories/booking_repository.dart';
import '../repositories/trip_repository.dart';

typedef _Journey = (ShuttleRoute, Trip);

GoRouter createAppRouter({required AppClock clock, SelectionStore? store}) {
  int visit = 0;
  TripSelection? link;
  return GoRouter(
    redirect: (_, state) {
      final uri = state.uri;
      if (uri.hasScheme || uri.hasAuthority) {
        final selection = parseSelection(uri);
        if (selection == null) return '/';
        link = selection;
        // A repeated platform URI must still reach an already mounted screen.
        return '/?visit=${++visit}';
      }
      if (uri.path != '/' &&
          uri.path != '/book' &&
          uri.path != '/my-bookings') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) {
          final incoming = state.uri.queryParameters['visit'] == '$visit'
              ? link
              : null;
          return ChangeNotifierProvider(
            create: (context) => TripsViewModel(
              repository: context.read<TripRepository>(),
              clock: clock,
              store: store,
              initialLink: incoming,
            )..initialize(),
            builder: (context, _) => ChangeNotifierProvider(
              create: (context) => MyBookingsViewModel(
                repository: context.read<BookingRepository>(),
                clock: clock,
                onCancelled: context.read<TripsViewModel>().applyBooking,
              ),
              child: TripsScreen(
                link: incoming,
                visit: visit,
                myBookings: const MyBookingsScreen(embedded: true),
                onBook: (trip) => _book(context, trip),
              ),
            ),
          );
        },
        routes: [
          GoRoute(
            path: 'my-bookings',
            redirect: (_, state) =>
                state.extra is ValueChanged<BookingResult> ? null : '/',
            builder: (context, state) => ChangeNotifierProvider(
              create: (context) => MyBookingsViewModel(
                repository: context.read<BookingRepository>(),
                clock: clock,
                onCancelled: state.extra! as ValueChanged<BookingResult>,
              ),
              child: const MyBookingsScreen(),
            ),
          ),
          GoRoute(
            path: 'book',
            redirect: (_, state) => state.extra is _Journey ? null : '/',
            builder: (context, state) {
              final (route, trip) = state.extra! as _Journey;
              return ChangeNotifierProvider(
                create: (context) => BookingViewModel(
                  trip: trip,
                  repository: context.read<BookingRepository>(),
                  clock: clock,
                ),
                child: BookingScreen(route: route),
              );
            },
          ),
        ],
      ),
    ],
  );
}

Future<void> _book(BuildContext context, Trip trip) async {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  final model = context.read<TripsViewModel>();
  final route = model.routes.items.firstWhere((r) => r.id == trip.routeId);
  final result = await context.push<BookingResult>(
    '/book',
    extra: (route, trip),
  );
  if (!context.mounted || result == null) return;
  model.applyBooking(result);
  final count = result.booking.seats;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Focus(
          autofocus: true,
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n(context).success(
                count.toString(),
                count == 1 ? l10n(context).seat : l10n(context).seatPlural,
                result.booking.id,
              ),
            ),
          ),
        ),
        showCloseIcon: true,
      ),
    );
}
