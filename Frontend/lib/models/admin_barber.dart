import 'api_json.dart';

class AdminBarber {
  const AdminBarber({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.bio,
    required this.experienceYears,
    required this.isActive,
    required this.isAvailable,
  });

  factory AdminBarber.fromJson(Map<String, dynamic> json) {
    final isActive = json['is_active'];
    final isAvailable = json['is_available'];
    if (isActive is! bool || isAvailable is! bool) {
      throw const FormatException('Status barber dari server tidak valid.');
    }

    return AdminBarber(
      id: requiredJsonString(json, 'id'),
      fullName: requiredJsonString(json, 'full_name'),
      email: requiredJsonString(json, 'email'),
      phoneNumber: requiredJsonString(json, 'phone_number'),
      bio: optionalJsonString(json, 'bio'),
      experienceYears: requiredJsonInt(json, 'experience_years'),
      isActive: isActive,
      isAvailable: isAvailable,
    );
  }

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String? bio;
  final int experienceYears;
  final bool isActive;
  final bool isAvailable;
}
