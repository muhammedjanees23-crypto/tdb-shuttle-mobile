import 'package:flutter/material.dart';
import 'package:tdb_shuttle_mobile/l10n/generated/app_localizations.dart';
import 'package:tdb_shuttle_mobile/l10n/generated/app_localizations_en.dart';

import '../errors/shuttle_exception.dart';

AppLocalizations l10n(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    AppLocalizationsEn();
String localeOf(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ml' ? 'ml' : 'en_US';
String place(BuildContext context, String value) => switch (value) {
  'Nilakkal' => l10n(context).nilakkal,
  'Pamba' => l10n(context).pamba,
  'Erumely' => l10n(context).erumely,
  _ => value,
};
String errorText(
  BuildContext context,
  ShuttleException error,
) => switch (error) {
  ShuttleException.invalidKey => l10n(context).errorInvalidKey,
  ShuttleException.conflictingRequest => l10n(context).errorConflictingRequest,
  ShuttleException.outcomeUnknown => l10n(context).errorOutcomeUnknown,
  ShuttleException.unexpected => l10n(context).errorUnexpected,
  ShuttleException.network => l10n(context).errorNetwork,
  ShuttleException.offline => l10n(context).errorOffline,
  ShuttleException.timeout => l10n(context).errorTimeout,
  ShuttleException.unknownRoute => l10n(context).errorUnknownRoute,
  ShuttleException.unknownTrip => l10n(context).errorUnknownTrip,
  ShuttleException.invalidName => l10n(context).errorInvalidName,
  ShuttleException.invalidPhone => l10n(context).errorInvalidPhone,
  ShuttleException.invalidSeats => l10n(context).errorInvalidSeats,
  ShuttleException.insufficientSeats => l10n(context).errorInsufficientSeats,
  ShuttleException.departed => l10n(context).errorDeparted,
  ShuttleException.unknownBooking => l10n(context).errorUnknownBooking,
  ShuttleException.alreadyCancelled => l10n(context).errorAlreadyCancelled,
};
