import 'api_json.dart';

class LoyaltyTransaction {
  const LoyaltyTransaction({
    required this.id,
    required this.bookingId,
    required this.type,
    required this.points,
    required this.description,
    required this.createdAt,
  });

  factory LoyaltyTransaction.fromJson(Map<String, dynamic> json) {
    return LoyaltyTransaction(
      id: requiredJsonString(json, 'id'),
      bookingId: optionalJsonString(json, 'booking_id'),
      type: requiredJsonString(json, 'transaction_type'),
      points: requiredJsonInt(json, 'points'),
      description: optionalJsonString(json, 'description'),
      createdAt: requiredJsonDateTime(json, 'created_at'),
    );
  }

  final String id;
  final String? bookingId;
  final String type;
  final int points;
  final String? description;
  final DateTime createdAt;
}
