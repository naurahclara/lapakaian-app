import 'package:flutter_test/flutter_test.dart';
import 'package:lapakaian_app/models/review.dart';

void main() {
  group('Review.fromJson', () {
    test('membaca satu ulasan dari API Django', () {
      final review = Review.fromJson({
        'id': '3f2b0c1e-0000-4000-8000-000000000001',
        'username': 'joanna',
        'rating': 4,
        'komentar': 'Bahannya adem',
        'created_at': '2026-12-08T10:00:00Z',
        'created_display': '08 Dec 2026',
        'is_edited': true,
        'is_owner': true,
      });

      expect(review.id, '3f2b0c1e-0000-4000-8000-000000000001');
      expect(review.username, 'joanna');
      expect(review.rating, 4);
      expect(review.komentar, 'Bahannya adem');
      expect(review.createdDisplay, '08 Dec 2026');
      expect(review.isEdited, isTrue);
      expect(review.isOwner, isTrue);
    });

    test('memakai nilai aman untuk field yang hilang atau salah format', () {
      final review = Review.fromJson({'rating': 'bukan angka', 'is_owner': 'ya'});

      expect(review.id, isEmpty);
      expect(review.username, isEmpty);
      expect(review.rating, 0);
      expect(review.isOwner, isFalse);
      expect(Review.fromJson({'rating': 9}).rating, 5);
    });
  });

  group('ReviewSummary.fromJson', () {
    test('membaca ringkasan dan daftar ulasan', () {
      final summary = ReviewSummary.fromJson({
        'status': true,
        'sort': 'terbaru',
        'jumlah': 2,
        'rata_rata': 3.5,
        'can_review': false,
        'review_message': 'Kamu sudah mengulas produk ini.',
        'my_review_id': 'abc',
        'reviews': [
          {'id': 'abc', 'username': 'a', 'rating': 5, 'is_owner': true},
          {'id': 'def', 'username': 'b', 'rating': 2},
          'bukan map',
        ],
      });

      expect(summary.jumlah, 2);
      expect(summary.rataRata, 3.5);
      expect(summary.canReview, isFalse);
      expect(summary.reviewMessage, 'Kamu sudah mengulas produk ini.');
      expect(summary.myReviewId, 'abc');
      expect(summary.reviews.map((r) => r.rating), [5, 2]);
    });

    test('rata-rata bulat (int) dan respons kosong tetap terbaca', () {
      expect(ReviewSummary.fromJson({'rata_rata': 5}).rataRata, 5.0);

      final empty = ReviewSummary.fromJson({});
      expect(empty.jumlah, 0);
      expect(empty.rataRata, 0);
      expect(empty.canReview, isFalse);
      expect(empty.myReviewId, isNull);
      expect(empty.reviews, isEmpty);
    });
  });

  group('ReviewTarget', () {
    test('URL ulasan produk sesuai ulasan/urls.py', () {
      const target = ReviewTarget.product(12, 'Kemeja Flanel');
      expect(target.isProduct, isTrue);
      expect(target.label, 'produk');
      expect(target.listPath, '/ulasan/api/produk/12/');
      expect(target.createPath, '/ulasan/api/produk/12/tambah/');
    });

    test('URL ulasan toko meng-encode username', () {
      const target = ReviewTarget.store('toko budi', 'Toko Budi');
      expect(target.isProduct, isFalse);
      expect(target.label, 'toko');
      expect(target.listPath, '/ulasan/api/toko/toko%20budi/');
      expect(target.createPath, '/ulasan/api/toko/toko%20budi/tambah/');
    });

    test('URL edit dan hapus', () {
      expect(ReviewTarget.editPath('abc'), '/ulasan/api/abc/edit/');
      expect(ReviewTarget.deletePath('abc'), '/ulasan/api/abc/hapus/');
    });
  });

  group('ReviewResponse', () {
    test('membaca status, pesan, dan error per field', () {
      final res = {
        'status': false,
        'message': 'Ulasan gagal dikirim. Periksa kembali isian kamu.',
        'errors': {
          'rating': [
            {'message': 'Rating harus antara 1 sampai 5.', 'code': 'invalid_choice'},
          ],
          'komentar': ['Komentar tidak boleh kosong.'],
        },
      };

      expect(ReviewResponse.isOk(res), isFalse);
      expect(ReviewResponse.isOk({'status': true}), isTrue);
      expect(ReviewResponse.isOk('bukan map'), isFalse);
      expect(ReviewResponse.message(res, 'x'), 'Ulasan gagal dikirim. Periksa kembali isian kamu.');
      expect(ReviewResponse.message({}, 'fallback'), 'fallback');
      expect(ReviewResponse.fieldErrors(res), {
        'rating': 'Rating harus antara 1 sampai 5.',
        'komentar': 'Komentar tidak boleh kosong.',
      });
    });
  });
}
