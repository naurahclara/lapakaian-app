import 'package:flutter_test/flutter_test.dart';
import 'package:lapakaian_app/models/product.dart';

void main() {
  group('Product.fromJson', () {
    test('membaca payload detail produk dari API Django', () {
      final product = Product.fromJson({
        'id': 7,
        'name': 'Linen blazer krem',
        'brand': 'Uniqlo',
        'size': 'M',
        'price': 85000,
        'price_display': 'Rp85.000',
        'category': 'outerwear',
        'category_display': 'Outerwear',
        'condition': 'good',
        'condition_display': 'Baik',
        'status': 'active',
        'status_display': 'Aktif',
        'description': 'Masih bagus',
        'image_url': '/media/product_images/blazer.jpg',
        'images': [
          {'url': '/media/product_images/blazer.jpg', 'alt_text': 'Tampak depan'},
        ],
        'detail_url': '/listing/7/',
        'store_url': '/toko/naurah/',
        'seller': 'naurah',
        'created_at': '2026-12-01T10:20:30Z',
        'updated_at': '2026-12-02T10:20:30Z',
      });

      expect(product.id, 7);
      expect(product.name, 'Linen blazer krem');
      expect(product.price, 85000);
      expect(product.categoryDisplay, 'Outerwear');
      expect(product.isSold, isFalse);
      expect(product.images, hasLength(1));
      expect(product.images.first.altText, 'Tampak depan');
      expect(product.seller, 'naurah');
      expect(product.createdAt?.year, 2026);
    });

    test('status sold ditandai lewat isSold', () {
      final product = Product.fromJson({
        'id': 1,
        'name': 'Produk',
        'status': 'sold',
        'price_display': 'Rp1.000',
      });

      expect(product.isSold, isTrue);
    });

    test('memakai nilai aman untuk field opsional yang hilang', () {
      final product = Product.fromJson({
        'id': 2,
        'name': 'Produk minimal',
        'price_display': 'Rp1.000',
      });

      expect(product.brand, isEmpty);
      expect(product.size, isEmpty);
      expect(product.imageUrl, isNull);
      expect(product.images, isEmpty);
      expect(product.status, 'active');
      expect(product.price, 0);
      expect(product.isOwner, isFalse);
      expect(product.inWishlist, isFalse);
    });

    test('membaca status kepemilikan dan wishlist dari JSON', () {
      final product = Product.fromJson({
        'id': 3,
        'name': 'Produk',
        'is_owner': true,
        'in_wishlist': true,
      });

      expect(product.isOwner, isTrue);
      expect(product.inWishlist, isTrue);
    });

    test('field minimal yang dipakai catalog.dart tetap berfungsi', () {
      const product = Product(
        id: 1,
        name: 'Kemeja linen',
        brand: 'Lokal',
        size: 'M',
        priceDisplay: 'Rp65.000',
      );

      expect(product.isSold, isFalse);
      expect(product.category, isEmpty);
    });
  });
}
