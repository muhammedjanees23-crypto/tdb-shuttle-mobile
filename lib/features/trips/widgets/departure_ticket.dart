import '../../../core/utils/localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/trip.dart';
import '../../../shared/widgets/ticket_divider.dart';
import '../viewmodels/trips_view_model.dart';

class DepartureTicket extends StatelessWidget {
  const DepartureTicket({
    super.key,
    required this.trip,
    required this.availability,
    this.onBook,
  });
  final Trip trip;
  final TripAvailability availability;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat(
      'h:mm a',
      localeOf(context),
    ).format(trip.departureUtc.add(IstTime.offset));
    final colors = Theme.of(context).colorScheme;
    final available = availability == TripAvailability.available;
    final (status, icon, ink, tint) = switch (availability) {
      TripAvailability.departed => (
        l10n(context).departed,
        Icons.schedule,
        AppTheme.muted,
        const Color(0xFFEEEFEF),
      ),
      TripAvailability.fullyBooked => (
        l10n(context).fullyBooked,
        Icons.block,
        colors.error,
        const Color(0xFFFFEFEC),
      ),
      TripAvailability.available when trip.remainingSeats <= 4 => (
        l10n(context).fewSeats,
        Icons.timelapse,
        const Color(0xFF754600),
        const Color(0xFFFCEDD0),
      ),
      _ => (
        l10n(context).available,
        Icons.check_circle_outline,
        const Color(0xFF20563D),
        const Color(0xFFE6F2E8),
      ),
    };
    return Semantics(
      container: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    time,
                    semanticsLabel: l10n(context).departureTime(time),
                    style: TextStyle(
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: available ? colors.onSurface : AppTheme.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 16, color: ink),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              status,
                              style: TextStyle(
                                color: ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const TicketDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (available) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_seat_outlined,
                          color: AppTheme.muted,
                          size: 21,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${trip.remainingSeats}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 20,
                                  ),
                                ),
                                TextSpan(
                                  text: trip.remainingSeats == 1
                                      ? l10n(context).seatLeft
                                      : l10n(context).seatsLeft,
                                ),
                              ],
                            ),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                    FilledButton(
                      onPressed: onBook,
                      child: Text(l10n(context).bookSeats),
                    ),
                  ] else
                    Text(
                      availability == TripAvailability.departed
                          ? l10n(context).bookingClosed
                          : l10n(context).noSeats,
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 16,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
