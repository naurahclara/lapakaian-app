import '../api.dart';
import 'product.dart';

/// Satu item wishlist: produk yang disimpan user + catatan pribadinya.
class WishlistItem {
  final int id;
  final String note;
  final DateTime? createdAt;
  final Product product;

  const WishlistItem({
    required this.id,
    required this.note,
    required this.createdAt,
    required this.product,
  });

  factory WishlistItem.fromJson(Map<String, dynamic> j) => WishlistItem(
        id: asInt(j['id']),
        note: j['note']?.toString() ?? '',
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
        product: Product.fromJson(asMap(j['product'])),
      );
}

/// Pilihan filter katalog yang dikirim Django (diambil dari produk yang ada di database).
class CatalogOptions {
  final List<String> brands;
  final List<String> sizes;
  final List<Choice> conditions;
  final List<Choice> categories;
  final List<Choice> sorts;

  const CatalogOptions({
    this.brands = const [],
    this.sizes = const [],
    this.conditions = const [],
    this.categories = const [],
    this.sorts = const [],
  });

  factory CatalogOptions.fromJson(Map<String, dynamic> j) => CatalogOptions(
        brands: asStringList(j['brands']),
        sizes: asStringList(j['sizes']),
        conditions: Choice.listFrom(j['conditions']),
        categories: Choice.listFrom(j['categories']),
        sorts: Choice.listFrom(j['sorts']),
      );
}
