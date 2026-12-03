import 'api_json.dart';

class CustomerNotification {
  const CustomerNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  factory CustomerNotification.fromJson(Map<String, dynamic> json) {
    final isRead = json['is_read'];
    if (isRead is! bool) {
      throw const FormatException('Status notifikasi dari server tidak valid.');
    }

    return CustomerNotification(
      id: requiredJsonString(json, 'id'),
      title: requiredJsonString(json, 'title'),
      message: requiredJsonString(json, 'message'),
      type: requiredJsonString(json, 'notification_type'),
      isRead: isRead,
      createdAt: requiredJsonDateTime(json, 'created_at'),
    );
  }

  final String id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;

  CustomerNotification copyWith({bool? isRead}) {
    return CustomerNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
