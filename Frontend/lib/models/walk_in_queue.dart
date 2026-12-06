import 'api_json.dart';

class WalkInQueue {
  const WalkInQueue({
    required this.queueNumber,
    required this.customerName,
    required this.barberName,
    required this.serviceName,
    required this.totalPrice,
    required this.durationMinutes,
    required this.estimatedStartAt,
    required this.waitMinutes,
  });

  factory WalkInQueue.fromJson(Map<String, dynamic> json) => WalkInQueue(
    queueNumber: requiredJsonInt(json, 'queue_number'),
    customerName: requiredJsonString(json, 'customer_name'),
    barberName: requiredJsonString(json, 'barber_name'),
    serviceName: requiredJsonString(json, 'service_name'),
    totalPrice: requiredJsonDouble(json, 'total_price'),
    durationMinutes: requiredJsonInt(json, 'duration_minutes'),
    estimatedStartAt: optionalJsonDateTime(json, 'estimated_start_at'),
    waitMinutes: json['wait_minutes'] == null
        ? null
        : requiredJsonInt(json, 'wait_minutes'),
  );

  final int queueNumber;
  final String customerName;
  final String barberName;
  final String serviceName;
  final double totalPrice;
  final int durationMinutes;
  final DateTime? estimatedStartAt;
  final int? waitMinutes;
}
