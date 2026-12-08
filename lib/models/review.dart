// Modul Ulasan — model data dari web service DRF `/ulasan/api/...`.
//
// Helper pembaca JSON di file ini sengaja privat (atau static di ReviewResponse)
// supaya tidak bentrok nama dengan helper bersama di lib/api.dart, karena halaman
// lain (detail produk, detail toko) meng-import kedua file sekaligus.

Map<String, dynamic> _asMap(dynamic data) =>
    data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

/// Pembaca respons web service ulasan: {"status": true/false, "message": "...", ...}.
class ReviewResponse {
  ReviewResponse._();

  static Map<String, dynamic> asMap(dynamic res) => _asMap(res);

  /// true kalau Django membalas {"status": true, ...}.
  static bool isOk(dynamic res) => res is Map && res['status'] == true;

  /// Error per field dari Django: {"rating": [{"message": "...", "code": "..."}]}
  /// atau {"rating": ["..."]} -> {"rating": "..."}.
  static Map<String, String> fieldErrors(dynamic res) {
    final errors = _asMap(res)['errors'];
    final result = <String, String>{};
    if (errors is Map) {
      errors.forEach((field, messages) {
        if (messages is List && messages.isNotEmpty) {
          final first = messages.first;
          result[field.toString()] =
              first is Map ? (first['message'] ?? '').toString() : first.toString();
        } else if (messages != null) {
          result[field.toString()] = messages.toString();
        }
      });
    }
    return result;
  }

  /// Pesan untuk ditampilkan: `message` dari server, kalau kosong pakai [fallback].
  static String message(dynamic res, String fallback) {
    final message = _asMap(res)['message'] ?? _asMap(res)['detail'];
    if (message == null || message.toString().isEmpty) return fallback;
    return message.toString();
  }
}

/// Satu ulasan dari web service Django (untuk produk ATAU toko).
class Review {
  final String id;
  final String username;
  final int rating;
  final String komentar;
  final String createdDisplay;
  final bool isEdited;
  final bool isOwner;

  const Review({
    required this.id,
    required this.username,
    required this.rating,
    required this.komentar,
    required this.createdDisplay,
    required this.isEdited,
    required this.isOwner,
  });

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: j['id']?.toString() ?? '',
        username: j['username']?.toString() ?? '',
        rating: _asInt(j['rating']).clamp(0, 5),
        komentar: j['komentar']?.toString() ?? '',
        createdDisplay: j['created_display']?.toString() ?? '',
        isEdited: j['is_edited'] == true,
        isOwner: j['is_owner'] == true,
      );
}

/// Ringkasan daftar ulasan: rata-rata, jumlah, dan apakah user boleh menulis ulasan.
class ReviewSummary {
  final int jumlah;
  final double rataRata;
  final bool canReview;

  /// Alasan tombol "Tulis ulasan" tidak muncul (kosong kalau boleh menulis).
  final String reviewMessage;

  /// id ulasan milik user yang login untuk target ini, null kalau belum ada.
  final String? myReviewId;
  final List<Review> reviews;

  const ReviewSummary({
    required this.jumlah,
    required this.rataRata,
    required this.canReview,
    required this.reviewMessage,
    required this.reviews,
    this.myReviewId,
  });

  factory ReviewSummary.fromJson(Map<String, dynamic> j) {
    final rawReviews = j['reviews'];
    final reviews = rawReviews is List
        ? rawReviews.whereType<Map>().map((r) => Review.fromJson(_asMap(r))).toList()
        : <Review>[];
    final myReviewId = j['my_review_id']?.toString();
    return ReviewSummary(
      jumlah: _asInt(j['jumlah'], reviews.length),
      rataRata: double.tryParse(j['rata_rata']?.toString() ?? '') ?? 0.0,
      canReview: j['can_review'] == true,
      reviewMessage: j['review_message']?.toString() ?? '',
      myReviewId: (myReviewId == null || myReviewId.isEmpty) ? null : myReviewId,
      reviews: reviews,
    );
  }
}

/// Sasaran ulasan: satu produk (berdasarkan id) atau satu toko (berdasarkan username pemilik).
class ReviewTarget {
  final int? productId;
  final String? storeUsername;
  final String title;

  const ReviewTarget.product(int id, this.title)
      : productId = id,
        storeUsername = null;

  const ReviewTarget.store(String username, this.title)
      : productId = null,
        storeUsername = username;

  bool get isProduct => productId != null;

  /// 'produk' atau 'toko', dipakai di teks tampilan.
  String get label => isProduct ? 'produk' : 'toko';

  /// GET daftar ulasan: `/ulasan/api/produk/<id>/` atau `/ulasan/api/toko/<username>/`.
  String get listPath => isProduct
      ? '/ulasan/api/produk/$productId/'
      : '/ulasan/api/toko/${Uri.encodeComponent(storeUsername ?? '')}/';

  /// POST ulasan baru.
  String get createPath => '${listPath}tambah/';

  /// POST edit ulasan sendiri.
  static String editPath(String reviewId) => '/ulasan/api/$reviewId/edit/';

  /// POST hapus ulasan sendiri.
  static String deletePath(String reviewId) => '/ulasan/api/$reviewId/hapus/';
}
