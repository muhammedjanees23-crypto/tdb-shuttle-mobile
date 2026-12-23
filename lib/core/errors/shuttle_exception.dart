/// Stable failure codes for presentation mapping. Never include passenger data.
enum ShuttleException implements Exception {
  unexpected('Unable to load the requested information.'),
  network('The service is temporarily unavailable.'),
  offline('The connection is unavailable.'),
  timeout('The request timed out.'),
  unknownRoute('Route not found.'),
  unknownTrip('Trip not found.'),
  invalidName('Enter a passenger name.'),
  invalidPhone(
    'Enter an Indian mobile number or include + and the country code.',
  ),
  invalidSeats('Select at least one seat.'),
  insufficientSeats('There are not enough seats available.'),
  departed('This shuttle has already departed.'),
  unknownBooking('Booking not found.'),
  alreadyCancelled('This booking has already been cancelled.');

  const ShuttleException(this.message);
  final String message;
}
