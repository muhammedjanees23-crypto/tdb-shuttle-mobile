final class Trip {
  Trip({
    required this.id,
    required this.routeId,
    required DateTime departureUtc,
    required this.capacity,
    required this.remainingSeats,
  }) : departureUtc = departureUtc.toUtc() {
    if (capacity <= 0 || remainingSeats < 0 || remainingSeats > capacity) {
      throw ArgumentError('Invalid trip capacity or remaining inventory.');
    }
  }

  final String id;
  final String routeId;
  final DateTime departureUtc;
  final int capacity;
  final int remainingSeats;

  bool get isFull => remainingSeats == 0;
  bool hasDeparted(DateTime now) => !departureUtc.isAfter(now);
  bool isBookable(DateTime now) => !isFull && !hasDeparted(now);

  Trip withRemainingSeats(int seats) => Trip(
    id: id,
    routeId: routeId,
    departureUtc: departureUtc,
    capacity: capacity,
    remainingSeats: seats,
  );
}
