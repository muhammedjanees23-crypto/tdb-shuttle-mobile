import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/utils/ist_time.dart';
import '../features/booking/viewmodels/booking_view_model.dart';
import '../features/booking/views/booking_screen.dart';
import '../features/trips/viewmodels/trips_view_model.dart';
import '../features/trips/views/trips_screen.dart';
import '../models/booking_result.dart';
import '../models/shuttle_route.dart';
import '../models/trip.dart';
import '../repositories/booking_repository.dart';
import '../repositories/trip_repository.dart';

typedef _Journey = (ShuttleRoute, Trip);

GoRouter createAppRouter({required AppClock clock}) => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => ChangeNotifierProvider(
        create: (context) => TripsViewModel(
          repository: context.read<TripRepository>(),
          clock: clock,
        )..initialize(),
        builder: (context, _) =>
            TripsScreen(onBook: (trip) => _book(context, trip)),
      ),
      routes: [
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
        content: Text(
          'Booking confirmed. $count ${count == 1 ? 'seat' : 'seats'} reserved. Reference ${result.booking.id}.',
        ),
        showCloseIcon: true,
      ),
    );
}
