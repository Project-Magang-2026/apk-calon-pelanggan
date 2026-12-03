class PackageModel {
  final String id;
  final String name;
  final String speed;
  final String description;
  final int price;
  final bool isPopular;
  final bool isActive;

  const PackageModel({
    required this.id,
    required this.name,
    this.speed = '',
    this.description = '',
    required this.price,
    this.isPopular = false,
    this.isActive = true,
  });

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
      price: parsedPrice,
      isPopular:
          parseBool(json['is_popular'] ?? json['isPopular'], false),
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
      'price': price,
      'harga': price,
      'is_popular': isPopular,
      'isPopular': isPopular,
      'is_active': isActive,
      'isActive': isActive,
    };
  }
}