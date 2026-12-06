import 'api_json.dart';

class Booking {
  const Booking({
    required this.id,
    required this.bookingCode,
    required this.barberId,
    this.customerName,
    required this.barberName,
    this.source = 'online',
    this.queueNumber,
    this.estimatedStartAt,
    this.checkedInAt,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.totalPrice,
    required this.itemCount,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: requiredJsonString(json, 'id'),
      bookingCode: requiredJsonString(json, 'booking_code'),
      barberId: requiredJsonString(json, 'barber_id'),
      customerName: optionalJsonString(json, 'customer_name'),
      barberName: requiredJsonString(json, 'barber_name'),
      source: optionalJsonString(json, 'source') ?? 'online',
      queueNumber: json['queue_number'] == null
          ? null
          : requiredJsonInt(json, 'queue_number'),
      estimatedStartAt: optionalJsonDateTime(json, 'estimated_start_at'),
      checkedInAt: optionalJsonDateTime(json, 'checked_in_at'),
      startAt: requiredJsonDateTime(json, 'start_at'),
      endAt: requiredJsonDateTime(json, 'end_at'),
      status: requiredJsonString(json, 'status'),
      totalPrice: requiredJsonDouble(json, 'total_price'),
      itemCount: requiredJsonInt(json, 'item_count'),
    );
  }

  final String id;
  final String bookingCode;
  final String barberId;
  final String? customerName;
  final String barberName;
  final String source;
  final int? queueNumber;
  final DateTime? estimatedStartAt;
  final DateTime? checkedInAt;
  final DateTime startAt;
  final DateTime endAt;
  final String status;
  final double totalPrice;
  final int itemCount;
}
