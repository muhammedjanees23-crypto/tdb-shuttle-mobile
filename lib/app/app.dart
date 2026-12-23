import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../repositories/booking_repository.dart';
import '../repositories/trip_repository.dart';

class ShuttleApp extends StatelessWidget {
  const ShuttleApp({
    super.key,
    required this.router,
    required this.tripRepository,
    required this.bookingRepository,
  });

  final GoRouter router;
  final TripRepository tripRepository;
  final BookingRepository bookingRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<TripRepository>.value(value: tripRepository),
        Provider<BookingRepository>.value(value: bookingRepository),
      ],
      child: MaterialApp.router(
        title: 'Pilgrim Shuttle',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: router,
      ),
    );
  }
}
