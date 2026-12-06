import 'api_json.dart';

class BookingDetails {
  const BookingDetails({
    required this.id,
    required this.bookingCode,
    required this.customerId,
    required this.customerName,
    required this.barberId,
    required this.barberName,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.source,
    required this.totalPrice,
    required this.voucherId,
    required this.voucherCode,
    required this.discountAmount,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    required this.items,
  });

  factory BookingDetails.fromJson(Map<String, dynamic> json) {
    return BookingDetails(
      id: requiredJsonString(json, 'id'),
      bookingCode: requiredJsonString(json, 'booking_code'),
      customerId: optionalJsonString(json, 'customer_id'),
      customerName: requiredJsonString(json, 'customer_name'),
      barberId: requiredJsonString(json, 'barber_id'),
      barberName: requiredJsonString(json, 'barber_name'),
      startAt: requiredJsonDateTime(json, 'start_at'),
      endAt: requiredJsonDateTime(json, 'end_at'),
      status: requiredJsonString(json, 'status'),
      source: optionalJsonString(json, 'source') ?? 'online',
      totalPrice: requiredJsonDouble(json, 'total_price'),
      voucherId: optionalJsonString(json, 'voucher_id'),
      voucherCode: optionalJsonString(json, 'voucher_code'),
      discountAmount: requiredJsonDouble(json, 'discount_amount'),
      notes: optionalJsonString(json, 'notes'),
      createdAt: requiredJsonDateTime(json, 'created_at'),
      updatedAt: requiredJsonDateTime(json, 'updated_at'),
      items: jsonObjectList(json['items'])
          .map(BookingServiceSnapshot.fromJson)
          .toList(growable: false),
    );
  }

  final String id;
  final String bookingCode;
  final String? customerId;
  final String customerName;
  final String barberId;
  final String barberName;
  final DateTime startAt;
  final DateTime endAt;
  final String status;
  final String source;
  final double totalPrice;
  final String? voucherId;
  final String? voucherCode;
  final double discountAmount;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<BookingServiceSnapshot> items;
}

class BookingServiceSnapshot {
  const BookingServiceSnapshot({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.quantity,
    required this.unitPrice,
    required this.durationMinutes,
    required this.subtotal,
  });

  factory BookingServiceSnapshot.fromJson(Map<String, dynamic> json) {
    return BookingServiceSnapshot(
      id: requiredJsonString(json, 'id'),
      serviceId: requiredJsonString(json, 'service_id'),
      serviceName: requiredJsonString(json, 'service_name'),
      quantity: requiredJsonInt(json, 'quantity'),
      unitPrice: requiredJsonDouble(json, 'unit_price'),
      durationMinutes: requiredJsonInt(json, 'duration_minutes'),
      subtotal: requiredJsonDouble(json, 'subtotal'),
    );
  }

  final String id;
  final String serviceId;
  final String serviceName;
  final int quantity;
  final double unitPrice;
  final int durationMinutes;
  final double subtotal;
}
