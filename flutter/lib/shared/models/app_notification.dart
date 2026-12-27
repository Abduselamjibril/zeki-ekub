class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.referenceId,
    required this.isRead,
    this.createdAt,
  });

  final int id;
  final int userId;
  final String title;
  final String body;
  final String type;
  final int? referenceId;
  final bool isRead;
  final String? createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      referenceId: (json['reference_id'] as num?)?.toInt(),
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at']?.toString(),
    );
  }
}
