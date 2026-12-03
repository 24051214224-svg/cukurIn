const int businessOpeningMinute = 12 * 60;
const int businessClosingMinute = 22 * 60;
const Duration _jakartaUtcOffset = Duration(hours: 7);

DateTime businessNow() => DateTime.now().toUtc().add(_jakartaUtcOffset);

DateTime businessTimeInstant(DateTime date, int hour, int minute) =>
    DateTime.utc(
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    ).subtract(_jakartaUtcOffset);
