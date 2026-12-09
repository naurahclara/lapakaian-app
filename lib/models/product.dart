const kCategoryChoices = <String, String>{
  'atasan': 'Atasan',
  'bawahan': 'Bawahan',
  'outerwear': 'Outerwear',
  'dress': 'Dress',
  'sepatu': 'Sepatu',
  'tas': 'Tas',
  'aksesori': 'Aksesori',
  'lainnya': 'Lainnya',
};

const kConditionChoices = <String, String>{
  'new': 'Baru',
  'like_new': 'Seperti Baru',
  'good': 'Baik',
  'fair': 'Cukup Baik',
};

const kStatusChoices = <String, String>{
  'active': 'Aktif',
  'sold': 'Terjual',
};

class ProductImage {
  final String url;
  final String altText;

  const ProductImage({required this.url, this.altText = ''});

  factory ProductImage.fromJson(Map<String, dynamic> j) => ProductImage(
        url: (j['url'] ?? '') as String,
        altText: (j['alt_text'] ?? '') as String,
      );
}

class Product {
  final int id;
  final String name;
  final String brand;
  final String size;
  final String priceDisplay;
  final String? imageUrl;

  // Populated by the detail/my-listings/create/edit endpoints; defaulted so
  // the minimal cards built elsewhere (catalog.dart's sample data) still work.
  final String description;
  final String category;
  final String categoryDisplay;
  final String condition;
  final String conditionDisplay;
  final int price;
  final String status;
  final String statusDisplay;
  final List<ProductImage> images;
  final String detailUrl;
  final String? storeUrl;
  final String seller;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isOwner;
  final bool inWishlist;

  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.size,
    required this.priceDisplay,
    this.imageUrl,
    this.description = '',
    this.category = '',
    this.categoryDisplay = '',
    this.condition = '',
    this.conditionDisplay = '',
    this.price = 0,
    this.status = 'active',
    this.statusDisplay = '',
    this.images = const [],
    this.detailUrl = '',
    this.storeUrl,
    this.seller = '',
    this.createdAt,
    this.updatedAt,
    this.isOwner = false,
    this.inWishlist = false,
  });

  bool get isSold => status == 'sold';

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'] as int,
        name: (j['name'] ?? '') as String,
        brand: (j['brand'] ?? '') as String,
        size: (j['size'] ?? '') as String,
        priceDisplay: (j['price_display'] ?? '') as String,
        imageUrl: (j['image_url'] as String?)?.isEmpty ?? true
            ? null
            : j['image_url'] as String,
        description: (j['description'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        categoryDisplay: (j['category_display'] ?? '') as String,
        condition: (j['condition'] ?? '') as String,
        conditionDisplay: (j['condition_display'] ?? '') as String,
        price: j['price'] is int
            ? j['price'] as int
            : int.tryParse('${j['price']}') ?? 0,
        status: (j['status'] ?? 'active') as String,
        statusDisplay: (j['status_display'] ?? '') as String,
        images: j['images'] is List
            ? (j['images'] as List)
                .map((e) => ProductImage.fromJson(e as Map<String, dynamic>))
                .toList()
            : const [],
        detailUrl: (j['detail_url'] ?? '') as String,
        storeUrl: j['store_url'] as String?,
        seller: (j['seller'] ?? '') as String,
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
        updatedAt: j['updated_at'] == null
            ? null
            : DateTime.tryParse(j['updated_at'].toString()),
        isOwner: j['is_owner'] == true,
        inWishlist: j['in_wishlist'] == true,
      );
}
