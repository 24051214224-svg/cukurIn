import 'api_json.dart';

class BarberService {
  const BarberService({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.durationMinutes,
    required this.isActive,
  });

  factory BarberService.fromJson(Map<String, dynamic> json) {
    final isActive = json['is_active'];
    if (isActive is! bool) {
      throw const FormatException('Status layanan barber tidak valid.');
    }

    return BarberService(
      id: requiredJsonString(json, 'id'),
      name: requiredJsonString(json, 'service_name'),
      description: optionalJsonString(json, 'description'),
      price: requiredJsonDouble(json, 'price'),
      durationMinutes: requiredJsonInt(json, 'duration_minutes'),
      isActive: isActive,
    );
  }

  final String id;
  final String name;
  final String? description;
  final double price;
  final int durationMinutes;
  final bool isActive;
}
