import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakaian_app/models/review.dart';
import 'package:lapakaian_app/screens/review_form.dart';
import 'package:lapakaian_app/screens/reviews.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

/// CookieRequest palsu: tidak ada request HTTP sungguhan, respons diatur dari test.
class FakeRequest extends CookieRequest {
  final List<String> gets = [];
  final List<MapEntry<String, dynamic>> posts = [];
  dynamic Function(String url) onGet;
  dynamic Function(String url, dynamic data) onPost;

  FakeRequest({required this.onGet, dynamic Function(String, dynamic)? onPost})
      : onPost = onPost ?? ((_, _) => {'status': true, 'message': 'OK'});

  @override
  Future<dynamic> get(String url) async {
    gets.add(url);
    return onGet(url);
  }

  @override
  Future<dynamic> post(String url, dynamic data) async {
    posts.add(MapEntry(url, data));
    return onPost(url, data);
  }
}

Map<String, dynamic> reviewJson(String id, String username, int rating,
        {bool owner = false}) =>
    {
      'id': id,
      'username': username,
      'rating': rating,
      'komentar': 'Komentar $username',
      'created_display': '08 Dec 2026',
      'is_edited': false,
      'is_owner': owner,
    };

Map<String, dynamic> listJson({
  List<Map<String, dynamic>> reviews = const [],
  bool canReview = false,
  String reviewMessage = '',
}) {
  final total = reviews.fold<int>(0, (sum, r) => sum + (r['rating'] as int));
  return {
    'status': true,
    'sort': 'terbaru',
    'jumlah': reviews.length,
    'rata_rata': reviews.isEmpty ? 0 : total / reviews.length,
    'can_review': canReview,
    'review_message': reviewMessage,
    'my_review_id': null,
    'reviews': reviews,
  };
}

Widget app(CookieRequest request, Widget home) {
  return Provider<CookieRequest>.value(
    value: request,
    child: MaterialApp(home: Scaffold(body: home)),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const product = ReviewTarget.product(7, 'Kemeja Flanel');
  const store = ReviewTarget.store('seller', 'Toko Seller');

  group('ReviewsPreview', () {
    testWidgets('menampilkan rata-rata, maksimal 2 ulasan, dan tombol tulis', (tester) async {
      final request = FakeRequest(
        onGet: (_) => listJson(canReview: true, reviews: [
          reviewJson('1', 'ani', 5),
          reviewJson('2', 'budi', 4),
          reviewJson('3', 'cici', 3),
        ]),
      );
      await tester.pumpWidget(app(request, const SingleChildScrollView(
        child: ReviewsPreview(target: product),
      )));
      await tester.pumpAndSettle();

      expect(request.gets.single, endsWith('/ulasan/api/produk/7/?sort=terbaru'));
      expect(find.text('Ulasan produk'), findsOneWidget);
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('(3 ulasan)'), findsOneWidget);
      expect(find.text('Komentar ani'), findsOneWidget);
      expect(find.text('Komentar budi'), findsOneWidget);
      expect(find.text('Komentar cici'), findsNothing);
      expect(find.text('Tulis ulasan'), findsOneWidget);
      expect(find.text('Lihat semua ulasan (3)'), findsOneWidget);
    });

    testWidgets('menampilkan alasan kalau tidak boleh menulis ulasan', (tester) async {
      final request = FakeRequest(
        onGet: (_) => listJson(reviewMessage: 'Kamu tidak bisa mengulas toko milikmu sendiri.'),
      );
      await tester.pumpWidget(app(request, const ReviewsPreview(target: store)));
      await tester.pumpAndSettle();

      expect(request.gets.single, endsWith('/ulasan/api/toko/seller/?sort=terbaru'));
      expect(find.text('Belum ada ulasan.'), findsOneWidget);
      expect(find.text('Tulis ulasan'), findsNothing);
      expect(find.text('Kamu tidak bisa mengulas toko milikmu sendiri.'), findsOneWidget);
      expect(find.text('Buka halaman ulasan'), findsOneWidget);
    });

    testWidgets('menampilkan pesan error dari server', (tester) async {
      final request = FakeRequest(
        onGet: (_) => {'status': false, 'message': 'Produk tidak ditemukan.'},
      );
      await tester.pumpWidget(app(request, const ReviewsPreview(target: product)));
      await tester.pumpAndSettle();

      expect(find.text('Produk tidak ditemukan.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
    });
  });

  group('ReviewsPage', () {
    testWidgets('mengurutkan berdasarkan rating', (tester) async {
      final request = FakeRequest(onGet: (_) => listJson(reviews: [reviewJson('1', 'ani', 5)]));
      await tester.pumpWidget(app(request, const ReviewsPage(target: product)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Rating tertinggi'));
      await tester.pumpAndSettle();

      expect(request.gets.last, endsWith('/ulasan/api/produk/7/?sort=rating'));
    });

    testWidgets('pemilik bisa menghapus ulasan setelah konfirmasi', (tester) async {
      var deleted = false;
      final request = FakeRequest(
        onGet: (_) => listJson(
          canReview: !deleted,
          reviews: deleted ? [] : [reviewJson('abc', 'joanna', 4, owner: true), reviewJson('x', 'ani', 5)],
        ),
        onPost: (url, _) {
          deleted = true;
          return {'status': true, 'message': 'Ulasan berhasil dihapus.'};
        },
      );
      await tester.pumpWidget(app(request, const ReviewsPage(target: product)));
      await tester.pumpAndSettle();

      expect(find.text('joanna (kamu)'), findsOneWidget);
      // Menu kelola hanya muncul di ulasan milik sendiri.
      expect(find.byTooltip('Kelola ulasan'), findsOneWidget);

      await tester.tap(find.byTooltip('Kelola ulasan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus ulasan?'), findsOneWidget);

      // Batal tidak mengirim request.
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(request.posts, isEmpty);

      await tester.tap(find.byTooltip('Kelola ulasan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(request.posts.single.key, endsWith('/ulasan/api/abc/hapus/'));
      expect(find.text('Ulasan berhasil dihapus.'), findsOneWidget);
      expect(find.text('Belum ada ulasan untuk produk ini.'), findsOneWidget);
    });
  });

  group('ReviewFormPage', () {
    testWidgets('memvalidasi rating dan komentar sebelum mengirim', (tester) async {
      final request = FakeRequest(onGet: (_) => {});
      await tester.pumpWidget(app(request, const ReviewFormPage(target: product)));

      await tester.tap(find.text('Kirim ulasan'));
      await tester.pumpAndSettle();

      // Kedua error muncul bersamaan (regresi: error komentar dulu hilang
      // saat pesan error rating disisipkan di atasnya).
      expect(find.text('Pilih rating 1 sampai 5.'), findsOneWidget);
      expect(find.text('Komentar tidak boleh kosong.'), findsOneWidget);
      expect(request.posts, isEmpty);

      await tester.tap(find.byKey(const ValueKey('rating-4')));
      await tester.tap(find.text('Kirim ulasan'));
      await tester.pumpAndSettle();

      expect(find.text('Komentar tidak boleh kosong.'), findsOneWidget);
      expect(request.posts, isEmpty);
    });

    testWidgets('mengirim ulasan baru ke endpoint tambah', (tester) async {
      final request = FakeRequest(
        onGet: (_) => {},
        onPost: (_, _) => {'status': true, 'message': 'Ulasan berhasil dikirim. Terima kasih!'},
      );
      await tester.pumpWidget(app(request, const ReviewFormPage(target: store)));

      await tester.tap(find.byKey(const ValueKey('rating-5')));
      await tester.enterText(find.byType(TextFormField), '  Penjualnya ramah  ');
      await tester.tap(find.text('Kirim ulasan'));
      await tester.pumpAndSettle();

      final post = request.posts.single;
      expect(post.key, endsWith('/ulasan/api/toko/seller/tambah/'));
      expect(post.value, {'rating': '5', 'komentar': 'Penjualnya ramah'});
    });

    testWidgets('mode edit mengisi data lama dan menampilkan error server', (tester) async {
      final request = FakeRequest(
        onGet: (_) => {},
        onPost: (_, _) => {
          'status': false,
          'message': 'Ulasan gagal diperbarui. Periksa kembali isian kamu.',
          'errors': {
            'komentar': [
              {'message': 'Komentar maksimal 1000 karakter.', 'code': 'max_length'},
            ],
          },
        },
      );
      const review = Review(
        id: 'abc',
        username: 'joanna',
        rating: 3,
        komentar: 'Lumayan',
        createdDisplay: '08 Dec 2026',
        isEdited: false,
        isOwner: true,
      );
      await tester.pumpWidget(app(request, const ReviewFormPage(target: product, review: review)));

      expect(find.text('Edit Ulasan'), findsOneWidget);
      expect(find.text('Lumayan'), findsOneWidget);
      expect(find.text('Cukup'), findsOneWidget);

      await tester.tap(find.text('Simpan perubahan'));
      await tester.pumpAndSettle();

      expect(request.posts.single.key, endsWith('/ulasan/api/abc/edit/'));
      expect(find.text('Komentar maksimal 1000 karakter.'), findsOneWidget);
      expect(find.text('Ulasan gagal diperbarui. Periksa kembali isian kamu.'), findsOneWidget);
    });
  });
}
