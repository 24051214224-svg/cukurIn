import 'api_json.dart';

class CustomerQueue {
  const CustomerQueue({
    required this.id,
    required this.bookingId,
    required this.barberId,
    required this.queueDate,
    required this.queueNumber,
    required this.status,
    required this.estimatedStartAt,
    required this.estimatedEndAt,
    required this.barberName,
    required this.bookingStatus,
  });

  factory CustomerQueue.fromJson(Map<String, dynamic> json) {
    return CustomerQueue(
      id: requiredJsonString(json, 'id'),
      bookingId: requiredJsonString(json, 'booking_id'),
      barberId: requiredJsonString(json, 'barber_id'),
      queueDate: requiredJsonString(json, 'queue_date'),
      queueNumber: requiredJsonInt(json, 'queue_number'),
      status: requiredJsonString(json, 'status'),
      estimatedStartAt: optionalJsonDateTime(json, 'estimated_start_at'),
      estimatedEndAt: optionalJsonDateTime(json, 'estimated_end_at'),
      barberName: requiredJsonString(json, 'barber_name'),
      bookingStatus: requiredJsonString(json, 'booking_status'),
    );
  }

  final String id;
  final String bookingId;
  final String barberId;
  final String queueDate;
  final int queueNumber;
  final String status;
  final DateTime? estimatedStartAt;
  final DateTime? estimatedEndAt;
  final String barberName;
  final String bookingStatus;
}
