import 'api_json.dart';

class ServiceItem {
  const ServiceItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.durationMinutes,
  });

  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    return ServiceItem(
      id: requiredJsonString(json, 'id'),
      name: requiredJsonString(json, 'service_name'),
      description: optionalJsonString(json, 'description'),
      price: requiredJsonDouble(json, 'price'),
      durationMinutes: requiredJsonInt(json, 'duration_minutes'),
    );
  }

  final String id;
  final String name;
  final String? description;
  final double price;
  final int durationMinutes;
}
