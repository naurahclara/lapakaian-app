import '../api.dart';

/// Profil toko dari web service Django.
class Store {
  final String username;
  final String name;
  final String initial;
  final String city;
  final String description;
  final String joinedDisplay;

  /// Hanya dikirim Django kalau user sudah masuk.
  final String? whatsappNumber;
  final String? whatsappUrl;
  final bool isOwner;
  final int totalProducts;
  final int availableProducts;
  final int soldProducts;

  const Store({
    required this.username,
    required this.name,
    required this.initial,
    required this.city,
    required this.description,
    required this.joinedDisplay,
    required this.whatsappNumber,
    required this.whatsappUrl,
    required this.isOwner,
    required this.totalProducts,
    required this.availableProducts,
    required this.soldProducts,
  });

  factory Store.fromJson(Map<String, dynamic> j) {
    final counts = asMap(j['counts']);
    final name = j['name']?.toString() ?? '';
    return Store(
      username: j['username']?.toString() ?? '',
      name: name,
      initial: j['initial']?.toString() ?? (name.isEmpty ? '?' : name[0].toUpperCase()),
      city: j['city']?.toString() ?? '',
      description: j['description']?.toString() ?? '',
      joinedDisplay: j['joined_display']?.toString() ?? '',
      whatsappNumber: j['whatsapp_number']?.toString(),
      whatsappUrl: j['whatsapp_url']?.toString(),
      isOwner: j['is_owner'] == true,
      totalProducts: asInt(counts['semua']),
      availableProducts: asInt(counts['tersedia']),
      soldProducts: asInt(counts['terjual']),
    );
  }
}

/// Satu baris size chart: ukuran badan (cm) untuk satu size di satu brand.
class SizeChart {
  final int id;
  final String brand;
  final String size;
  final int chestCm;
  final int lengthCm;
  final String? createdBy;
  final bool canManage;

  const SizeChart({
    required this.id,
    required this.brand,
    required this.size,
    required this.chestCm,
    required this.lengthCm,
    required this.createdBy,
    required this.canManage,
  });

  factory SizeChart.fromJson(Map<String, dynamic> j) => SizeChart(
        id: asInt(j['id']),
        brand: j['brand']?.toString() ?? '',
        size: j['size']?.toString() ?? '',
        chestCm: asInt(j['chest_cm']),
        lengthCm: asInt(j['length_cm']),
        createdBy: j['created_by']?.toString(),
        canManage: j['can_manage'] == true,
      );
}
