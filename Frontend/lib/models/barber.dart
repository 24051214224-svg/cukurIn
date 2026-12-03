import 'api_json.dart';

class Barber {
  const Barber({
    required this.id,
    required this.fullName,
    required this.profilePhotoUrl,
    required this.bio,
    required this.experienceYears,
    required this.isAvailable,
    required this.averageRating,
    required this.reviewCount,
    required this.portfolioCount,
  });

  factory Barber.fromJson(Map<String, dynamic> json) {
    return Barber(
      id: requiredJsonString(json, 'id'),
      fullName: requiredJsonString(json, 'full_name'),
      profilePhotoUrl: optionalJsonString(json, 'profile_photo_url'),
      bio: optionalJsonString(json, 'bio'),
      experienceYears: requiredJsonInt(json, 'experience_years'),
      isAvailable: json['is_available'] is bool
          ? json['is_available'] as bool
          : throw const FormatException(
              'Status barber dari server tidak valid.',
            ),
      averageRating: requiredJsonDouble(json, 'average_rating'),
      reviewCount: requiredJsonInt(json, 'review_count'),
      portfolioCount: requiredJsonInt(json, 'portfolio_count'),
    );
  }

  final String id;
  final String fullName;
  final String? profilePhotoUrl;
  final String? bio;
  final int experienceYears;
  final bool isAvailable;
  final double averageRating;
  final int reviewCount;
  final int portfolioCount;
}
