import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/storage/trip_selection.dart';
import '../l10n/generated/app_localizations.dart';
import '../repositories/booking_repository.dart';
import '../repositories/trip_repository.dart';

class ShuttleApp extends StatefulWidget {
  const ShuttleApp({
    super.key,
    required this.router,
    required this.tripRepository,
    required this.bookingRepository,
    this.store,
  });

  final GoRouter router;
  final TripRepository tripRepository;
  final BookingRepository bookingRepository;

  final SelectionStore? store;

  @override
  State<ShuttleApp> createState() => _ShuttleAppState();
}

class _ShuttleAppState extends State<ShuttleApp> {
  late Locale _locale = Locale(widget.store?.readLanguage() ?? 'en');
  void _changeLanguage(Locale locale) {
    setState(() => _locale = locale);
    widget.store?.saveLanguage(locale.languageCode);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ValueChanged<Locale>>.value(value: _changeLanguage),
        Provider<TripRepository>.value(value: widget.tripRepository),
        Provider<BookingRepository>.value(value: widget.bookingRepository),
      ],
      child: MaterialApp.router(
        onGenerateTitle: (context) => AppLocalizations.of(context).pilgrim,
        locale: _locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: widget.router,
      ),
    );
  }
}
