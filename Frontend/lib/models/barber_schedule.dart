import '../core/business_time.dart';
import 'api_json.dart';

class BarberWeeklySchedule {
  const BarberWeeklySchedule({
    required this.barberId,
    required this.barberIsAvailable,
    required this.schedules,
  });

  factory BarberWeeklySchedule.fromJson(Map<String, dynamic> json) {
    final available = json['barber_is_available'];
    if (available is! bool) {
      throw const FormatException('Status barber dari server tidak valid.');
    }

    return BarberWeeklySchedule(
      barberId: requiredJsonString(json, 'barber_id'),
      barberIsAvailable: available,
      schedules: jsonObjectList(json['schedules'])
          .map(BarberSchedule.fromJson)
          .toList(growable: false),
    );
  }

  final String barberId;
  final bool barberIsAvailable;
  final List<BarberSchedule> schedules;
}

class BarberSchedule {
  const BarberSchedule({
    required this.id,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.isAvailable,
  });

  factory BarberSchedule.fromJson(Map<String, dynamic> json) {
    final available = json['is_available'];
    if (available is! bool) {
      throw const FormatException('Status jadwal dari server tidak valid.');
    }

    return BarberSchedule(
      id: requiredJsonString(json, 'id'),
      dayOfWeek: requiredJsonInt(json, 'day_of_week'),
      startTime: requiredJsonString(json, 'start_time'),
      endTime: requiredJsonString(json, 'end_time'),
      isAvailable: available,
    );
  }

  final String id;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final bool isAvailable;

  int get startMinuteOfDay => _minuteOfDay(startTime);
  int get endMinuteOfDay => _minuteOfDay(endTime);
  int get bookableStartMinute => startMinuteOfDay < businessOpeningMinute
      ? businessOpeningMinute
      : startMinuteOfDay;
  int get bookableEndMinute => endMinuteOfDay > businessClosingMinute
      ? businessClosingMinute
      : endMinuteOfDay;
  bool get hasBookableBusinessHours => bookableStartMinute < bookableEndMinute;

  List<int> startMinutesForDuration(
    int durationMinutes, {
    int earliestStartMinute = businessOpeningMinute,
  }) {
    if (!isAvailable || !hasBookableBusinessHours || durationMinutes <= 0) {
      return const [];
    }

    final firstMinute = earliestStartMinute > bookableStartMinute
        ? earliestStartMinute
        : bookableStartMinute;
    final lastMinute = bookableEndMinute - durationMinutes;
    if (firstMinute > lastMinute) {
      return const [];
    }

    return List<int>.generate(
      lastMinute - firstMinute + 1,
      (index) => firstMinute + index,
      growable: false,
    );
  }

  bool canFitStartMinute(int startMinute, int durationMinutes) {
    final endMinute = startMinute + durationMinutes;
    return isAvailable &&
        durationMinutes > 0 &&
        hasBookableBusinessHours &&
        startMinute >= bookableStartMinute &&
        endMinute <= bookableEndMinute;
  }

  int _minuteOfDay(String value) {
    final parts = value.split(':');
    if (parts.length < 2) {
      throw const FormatException('Format jam kerja dari server tidak valid.');
    }
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }
}
