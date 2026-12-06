import 'api_json.dart';

enum BarberStatusCode {
  available('available'),
  serving('serving'),
  notStarted('not_started'),
  breakTime('break'),
  off('off'),
  unavailable('unavailable');

  const BarberStatusCode(this.apiValue);

  final String apiValue;

  static BarberStatusCode fromApiValue(String value) {
    return BarberStatusCode.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () =>
          throw const FormatException('Status barber dari server tidak valid.'),
    );
  }
}

class BarberWorkPeriod {
  const BarberWorkPeriod({required this.startTime, required this.endTime});

  factory BarberWorkPeriod.fromJson(Map<String, dynamic> json) {
    return BarberWorkPeriod(
      startTime: requiredJsonString(json, 'start_time'),
      endTime: requiredJsonString(json, 'end_time'),
    );
  }

  final String startTime;
  final String endTime;
}

class BarberStatus {
  const BarberStatus({
    required this.id,
    required this.fullName,
    required this.profilePhotoUrl,
    required this.status,
    required this.todaySchedule,
    required this.estimatedServiceEndAt,
    required this.estimateIsApproximate,
    required this.asOf,
  });

  factory BarberStatus.fromJson(Map<String, dynamic> json) {
    final approximate = json['estimate_is_approximate'];
    if (approximate is! bool) {
      throw const FormatException('Penanda estimasi barber tidak valid.');
    }

    return BarberStatus(
      id: requiredJsonString(json, 'id'),
      fullName: requiredJsonString(json, 'full_name'),
      profilePhotoUrl: optionalJsonString(json, 'profile_photo_url'),
      status: BarberStatusCode.fromApiValue(requiredJsonString(json, 'status')),
      todaySchedule: jsonObjectList(json['today_schedule'])
          .map(BarberWorkPeriod.fromJson)
          .toList(growable: false),
      estimatedServiceEndAt: optionalJsonDateTime(
        json,
        'estimated_service_end_at',
      ),
      estimateIsApproximate: approximate,
      asOf: requiredJsonDateTime(json, 'as_of'),
    );
  }

  final String id;
  final String fullName;
  final String? profilePhotoUrl;
  final BarberStatusCode status;
  final List<BarberWorkPeriod> todaySchedule;
  final DateTime? estimatedServiceEndAt;
  final bool estimateIsApproximate;
  final DateTime asOf;
}
