import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/trip.dart';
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
      'en_US',
    ).format(trip.departureUtc.add(IstTime.offset));
    final colors = Theme.of(context).colorScheme;
    final available = availability == TripAvailability.available;
    final (status, icon, ink, tint) = switch (availability) {
      TripAvailability.departed => (
        'Departed',
        Icons.schedule,
        AppTheme.muted,
        const Color(0xFFEEEFEF),
      ),
      TripAvailability.fullyBooked => (
        'Fully booked',
        Icons.block,
        colors.error,
        const Color(0xFFFFEFEC),
      ),
      TripAvailability.available when trip.remainingSeats <= 4 => (
        'Few seats',
        Icons.timelapse,
        const Color(0xFF754600),
        const Color(0xFFFCEDD0),
      ),
      _ => (
        'Available',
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
                    semanticsLabel: 'Departure $time IST',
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
            CustomPaint(
              painter: _Perforation(Theme.of(context).scaffoldBackgroundColor),
              child: const SizedBox(height: 10),
            ),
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
                                      ? ' seat left'
                                      : ' seats left',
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
                      child: const Text('Book seats'),
                    ),
                  ] else
                    Text(
                      availability == TripAvailability.departed
                          ? 'Booking closed'
                          : 'No seats remaining',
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

class _Perforation extends CustomPainter {
  const _Perforation(this.paper);
  final Color paper;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final ink = Paint()..color = AppTheme.line;
    for (double x = 14; x < size.width - 14; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), ink);
    }
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, y), 7, ink);
      canvas.drawCircle(Offset(x, y), 6, Paint()..color = paper);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => oldDelegate.paper != paper;
}
