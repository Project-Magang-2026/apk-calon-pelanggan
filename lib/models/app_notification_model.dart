class AppNotificationModel {
  final String id;
  final String title;
  final String body;
  final String role; // 'admin' | 'leader' | 'technician'
  final String? targetTechnician;
  final String category;
  final String? customerId;
  final DateTime createdAt;
  final bool fromPush;

  const AppNotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.role,
    this.targetTechnician,
    required this.category,
    this.customerId,
    required this.createdAt,
    this.fromPush = false,
  });

  AppNotificationModel copyWith({
    String? title,
    String? body,
    String? targetTechnician,
    String? category,
    String? customerId,
    DateTime? createdAt,
    bool? fromPush,
  }) {
    return AppNotificationModel(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      role: role,
      targetTechnician: targetTechnician ?? this.targetTechnician,
      category: category ?? this.category,
      customerId: customerId ?? this.customerId,
      createdAt: createdAt ?? this.createdAt,
      fromPush: fromPush ?? this.fromPush,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'role': role,
      'targetTechnician': targetTechnician,
      'category': category,
      'customerId': customerId,
      'createdAt': createdAt.toIso8601String(),
      'fromPush': fromPush,
    };
  }

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    return AppNotificationModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      role: (json['role'] ?? '').toString().toLowerCase(),
      targetTechnician: (json['targetTechnician'] as String?)?.trim(),
      category: (json['category'] ?? 'push').toString(),
      customerId: (json['customerId'] as String?)?.trim(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      fromPush: json['fromPush'] == true,
    );
  }
}
