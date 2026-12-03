class BookingItemRequest {
  const BookingItemRequest({required this.serviceId, this.quantity = 1});

  final String serviceId;
  final int quantity;

  Map<String, Object> toJson() => {
    'service_id': serviceId,
    'quantity': quantity,
  };
}

class CreateBookingRequest {
  const CreateBookingRequest({
    required this.barberId,
    required this.startAt,
    required this.items,
    this.notes,
    this.voucherCode,
  });

  final String barberId;
  final DateTime startAt;
  final List<BookingItemRequest> items;
  final String? notes;
  final String? voucherCode;

  Map<String, Object> toJson() {
    final json = <String, Object>{
      'barber_id': barberId,
      'start_at': startAt.toUtc().toIso8601String(),
      'items': items.map((item) => item.toJson()).toList(growable: false),
    };
    if (notes != null) {
      json['notes'] = notes!;
    }
    if (voucherCode != null) {
      json['voucher_code'] = voucherCode!;
    }
    return json;
  }
}
