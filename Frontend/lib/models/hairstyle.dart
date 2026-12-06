import 'api_json.dart';

class Hairstyle {
  const Hairstyle({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.faceShape,
    required this.hairType,
    required this.isActive,
  });

  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final String faceShape;
  final String hairType;
  final bool isActive;

  String get faceShapeLabel => switch (faceShape) {
    'oval' => 'Wajah oval',
    'round' => 'Wajah bulat',
    'square' => 'Wajah persegi',
    'heart' => 'Wajah hati',
    'oblong' => 'Wajah lonjong',
    'diamond' => 'Wajah diamond',
    'all' => 'Semua bentuk wajah',
    _ => faceShape,
  };

  String get hairTypeLabel => switch (hairType) {
    'straight' => 'Rambut lurus',
    'wavy' => 'Rambut bergelombang',
    'curly' => 'Rambut keriting',
    'coily' => 'Rambut ikal rapat',
    'all' => 'Semua jenis rambut',
    _ => hairType,
  };

  factory Hairstyle.fromJson(Map<String, dynamic> json) {
    final activeValue = json['is_active'];
    if (activeValue != null && activeValue is! bool) {
      throw const FormatException(
        'Status gaya rambut dari server tidak valid.',
      );
    }

    return Hairstyle(
      id: requiredJsonString(json, 'id'),
      name: requiredJsonString(json, 'hairstyle_name'),
      description: optionalJsonString(json, 'description'),
      imageUrl: optionalJsonString(json, 'image_url'),
      faceShape: requiredJsonString(json, 'face_shape'),
      hairType: requiredJsonString(json, 'hair_type'),
      isActive: activeValue as bool? ?? true,
    );
  }
}
