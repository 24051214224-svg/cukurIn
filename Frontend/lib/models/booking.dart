import 'api_json.dart';

class Booking {
  const Booking({
    required this.id,
    required this.bookingCode,
    required this.barberId,
    required this.barberName,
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
      barberName: requiredJsonString(json, 'barber_name'),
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
  final String barberName;
  final DateTime startAt;
  final DateTime endAt;
  final String status;
  final double totalPrice;
  final int itemCount;
}
