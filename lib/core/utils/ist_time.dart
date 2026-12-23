typedef AppClock = DateTime Function();

/// Date-only keys use UTC midnight as a calendar label, not an instant in IST.
abstract final class IstTime {
  static const offset = Duration(hours: 5, minutes: 30);

  static DateTime serviceDate(DateTime instant) =>
      dateKey(instant.toUtc().add(offset));

  static DateTime dateKey(DateTime calendarDate) =>
      DateTime.utc(calendarDate.year, calendarDate.month, calendarDate.day);

  static DateTime departureUtc(DateTime date, int hour, int minute) =>
      DateTime.utc(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      ).subtract(offset);
}
