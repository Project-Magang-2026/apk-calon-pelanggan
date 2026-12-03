class PackageModel {
  final String id;
  final String name;
  final String speed;
  final String description;
  final List<String> features;
  final int price;
  final bool isPopular;
  final bool isPromo;
  final bool isActive;

  const PackageModel({
    required this.id,
    required this.name,
    this.speed = '',
    this.description = '',
    this.features = const [],
    required this.price,
    this.isPopular = false,
    this.isPromo = false,
    this.isActive = true,
  });

  /// Kecepatan dalam satuan Mbps (contoh: "1 Gbps" -> 1000, "50 Mbps" -> 50).
  int get speedMbps {
    final s = speed.trim().toLowerCase();
    final match = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(s);
    if (match == null) return 0;
    final value = double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0;
    return s.contains('gbps') ? (value * 1000).round() : value.round();
  }

  /// Label kecepatan siap tampil (contoh: "100 Mbps" / "1 Gbps").
  String get formattedSpeed {
    if (speed.trim().isNotEmpty) return speed.trim();
    final mbps = speedMbps;
    return mbps > 0 ? formatSpeedLabel(mbps) : '-';
  }

  /// Harga dalam format Rupiah (contoh: "Rp 150.000").
  String get formattedPrice {
    final digits = price.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${price < 0 ? '-' : ''}Rp $buffer';
  }

  /// Format label kecepatan dari nilai Mbps (contoh: 1000 -> "1 Gbps").
  static String formatSpeedLabel(int speedMbps) {
    if (speedMbps >= 1000) {
      final gbps = speedMbps / 1000;
      final formatted = gbps % 1 == 0
          ? gbps.toInt().toString()
          : gbps.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      return '$formatted Gbps';
    }
    return '$speedMbps Mbps';
  }

  PackageModel copyWith({
    String? id,
    String? name,
    String? speed,
    String? description,
    List<String>? features,
    int? price,
    bool? isPopular,
    bool? isPromo,
    bool? isActive,
  }) {
    return PackageModel(
      id: id ?? this.id,
      name: name ?? this.name,
      speed: speed ?? this.speed,
      description: description ?? this.description,
      features: features ?? this.features,
      price: price ?? this.price,
      isPopular: isPopular ?? this.isPopular,
      isPromo: isPromo ?? this.isPromo,
      isActive: isActive ?? this.isActive,
    );
  }

  factory PackageModel.fromJson(Map<String, dynamic> json) {
    final rawPrice =
        json['price'] ?? json['harga'] ?? json['package_price'] ?? 0;
    final parsedPrice = rawPrice is num
        ? rawPrice.toInt()
        : int.tryParse(rawPrice.toString()) ?? 0;

    String parseSpeed(dynamic labelRaw, dynamic speedRaw) {
      final explicit = (labelRaw ?? '').toString().trim();
      if (explicit.isNotEmpty) return explicit;

      final s = (speedRaw ?? '').toString().trim();
      if (RegExp(r'gbps|mbps', caseSensitive: false).hasMatch(s)) return s;

      final numVal = double.tryParse(s.replaceAll(',', '.'));
      if (numVal != null && numVal > 0) {
        if (numVal >= 1000) {
          final gbps = numVal / 1000;
          final formatted = gbps % 1 == 0
              ? gbps.toInt().toString()
              : gbps.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
          return '$formatted Gbps';
        }
        final formattedMbps = numVal % 1 == 0
            ? numVal.toInt().toString()
            : numVal.toString();
        return '$formattedMbps Mbps';
      }
      return '';
    }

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

    List<String> parseFeatures(dynamic raw) {
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
      if (raw is String && raw.trim().isNotEmpty) {
        return raw
            .split('\n')
            .map((e) => e.replaceFirst(RegExp(r'^[✓✔•\-]\s*'), '').trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
      return [];
    }

    return PackageModel(
      id: (json['id'] ?? json['ID'] ?? '').toString(),
      name: (json['name'] ??
              json['nama_paket'] ??
              json['package_name'] ??
              json['title'] ??
              '')
          .toString()
          .trim(),
      speed: parseSpeed(
        json['speedLabel'] ?? json['speed_label'],
        json['speed'] ?? json['kecepatan'],
      ),
      description:
          (json['description'] ?? json['deskripsi'] ?? '').toString().trim(),
      features: parseFeatures(json['features'] ?? json['fitur']),
      price: parsedPrice,
      isPopular:
          parseBool(json['is_popular'] ?? json['isPopular'], false),
      isPromo:
          parseBool(json['is_promo'] ?? json['isPromo'], false),
      isActive:
          parseBool(json['is_active'] ?? json['isActive'], true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'nama_paket': name,
      'speed': speed,
      'speedLabel': speed,
      'kecepatan': speed,
      'description': description,
      'deskripsi': description,
      'features': features,
      'fitur': features,
      'price': price,
      'harga': price,
      'is_popular': isPopular,
      'isPopular': isPopular,
      'is_promo': isPromo,
      'isPromo': isPromo,
      'is_active': isActive,
      'isActive': isActive,
    };
  }
}