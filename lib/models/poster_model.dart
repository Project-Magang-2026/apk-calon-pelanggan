class PosterModel {
  final String imageUrl;
  final String title;
  final bool isActive;
  final DateTime? updatedAt;

  const PosterModel({
    required this.imageUrl,
    this.title = '',
    this.isActive = true,
    this.updatedAt,
  });

  bool get hasImage => imageUrl.trim().isNotEmpty;

  PosterModel copyWith({
    String? imageUrl,
    String? title,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return PosterModel(
      imageUrl: imageUrl ?? this.imageUrl,
      title: title ?? this.title,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory PosterModel.fromJson(Map<String, dynamic> json) {
    bool parseBool(dynamic val, bool fallback) {
      if (val is bool) return val;
      if (val is num) return val != 0;
      if (val is String) {
        final s = val.trim().toLowerCase();
        if (s == 'true' || s == '1') return true;
        if (s == 'false' || s == '0') return false;
      }
      return fallback;
    }

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      if (str.isEmpty || str.startsWith('0001-01-01')) return null;
      return DateTime.tryParse(str)?.toLocal();
    }

    return PosterModel(
      imageUrl: (json['imageUrl'] ??
              json['image_url'] ??
              json['posterUrl'] ??
              json['poster_url'] ??
              json['url'] ??
              '')
          .toString()
          .trim(),
      title: (json['title'] ?? json['judul'] ?? '').toString().trim(),
      isActive: parseBool(json['isActive'] ?? json['is_active'], true),
      updatedAt: parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'imageUrl': imageUrl,
      'image_url': imageUrl,
      'title': title,
      'isActive': isActive,
      'is_active': isActive,
    };
  }
}