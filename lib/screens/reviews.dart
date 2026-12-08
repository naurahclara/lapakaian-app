import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/review.dart';
import '../theme.dart';
import 'review_form.dart';

/// Modul Ulasan — daftar ulasan produk/toko.
/// GET  `/ulasan/api/produk/<id>/?sort=`   atau   `/ulasan/api/toko/<username>/?sort=`
/// POST `/ulasan/api/<review_id>/hapus/`
///
/// Dipakai dari halaman lain lewat:
///   ReviewsPreview(target: ReviewTarget.product(product.id, product.name))
///   ReviewsPreview(target: ReviewTarget.store(store.username, store.name))

/// Gagal memuat ulasan; [message] sudah siap ditampilkan ke pengguna.
class ReviewException implements Exception {
  final String message;
  const ReviewException(this.message);

  @override
  String toString() => message;
}

Future<ReviewSummary> fetchReviews(
  CookieRequest request,
  ReviewTarget target, {
  String sort = 'terbaru',
}) async {
  final url = Uri.parse('$baseUrl${target.listPath}').replace(queryParameters: {'sort': sort});
  final res = await request.get(url.toString());
  if (!ReviewResponse.isOk(res)) {
    throw ReviewException(ReviewResponse.message(res, 'Ulasan gagal dimuat.'));
  }
  return ReviewSummary.fromJson(ReviewResponse.asMap(res));
}

String _loadErrorMessage(Object error) => error is ReviewException
    ? error.message
    : 'Ulasan gagal dimuat. Pastikan server Django dapat diakses.';

/// Deretan 5 bintang untuk rating 1-5.
class StarRating extends StatelessWidget {
  final int rating;
  final double size;

  const StarRating({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Rating $rating dari 5',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= rating ? Icons.star : Icons.star_border,
            size: size,
            color: AppColors.ink,
          ),
      ]),
    );
  }
}

/// Satu ulasan. Kalau [onEdit]/[onDelete] diisi, pemilik ulasan mendapat menu edit/hapus.
class ReviewTile extends StatelessWidget {
  final Review review;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ReviewTile({super.key, required this.review, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final canManage = review.isOwner && (onEdit != null || onDelete != null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.border,
          child: Text(
            review.username.isEmpty ? '?' : review.username[0].toUpperCase(),
            style: GoogleFonts.archivo(color: AppColors.ink, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              review.isOwner ? '${review.username} (kamu)' : review.username,
              style: GoogleFonts.archivo(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Row(children: [
              StarRating(rating: review.rating, size: 14),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  review.isEdited ? '${review.createdDisplay} · diedit' : review.createdDisplay,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(review.komentar),
          ]),
        ),
        if (canManage)
          PopupMenuButton<String>(
            tooltip: 'Kelola ulasan',
            onSelected: (action) {
              if (action == 'edit') onEdit?.call();
              if (action == 'hapus') onDelete?.call();
            },
            itemBuilder: (context) => [
              if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (onDelete != null)
                PopupMenuItem(
                  value: 'hapus',
                  child: Text('Hapus', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
      ]),
    );
  }
}

/// Header rata-rata rating, mis. "4.5 ★★★★☆ (12 ulasan)".
class RatingHeader extends StatelessWidget {
  final ReviewSummary summary;

  const RatingHeader({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    if (summary.jumlah == 0) {
      return const Text('Belum ada ulasan.', style: TextStyle(color: AppColors.muted));
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          summary.rataRata.toStringAsFixed(1),
          style: GoogleFonts.archivo(fontSize: 28, fontWeight: FontWeight.w700),
        ),
        StarRating(rating: summary.rataRata.round(), size: 18),
        Text('(${summary.jumlah} ulasan)', style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

/// Ringkasan ulasan yang ditempel di halaman detail produk / toko:
/// rata-rata, 2 ulasan terbaru, tombol tulis ulasan, dan tombol lihat semua.
class ReviewsPreview extends StatefulWidget {
  final ReviewTarget target;

  const ReviewsPreview({super.key, required this.target});

  @override
  State<ReviewsPreview> createState() => _ReviewsPreviewState();
}

class _ReviewsPreviewState extends State<ReviewsPreview> {
  ReviewSummary? _summary;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = context.read<CookieRequest>();
    try {
      final summary = await fetchReviews(request, widget.target);
      if (mounted) {
        setState(() {
          _summary = summary;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _loadErrorMessage(e));
    }
  }

  Future<void> _openAll() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReviewsPage(target: widget.target)),
    );
    if (mounted) _load();
  }

  Future<void> _write() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ReviewFormPage(target: widget.target)),
    );
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        'Ulasan ${widget.target.label}',
        style: GoogleFonts.archivo(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      if (_error != null)
        Row(children: [
          Expanded(child: Text(_error!)),
          TextButton(onPressed: _load, child: const Text('Coba lagi')),
        ])
      else if (summary == null)
        const Center(
          child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
        )
      else ...[
        RatingHeader(summary: summary),
        for (final review in summary.reviews.take(2)) ReviewTile(review: review),
        const SizedBox(height: 8),
        if (summary.canReview)
          FilledButton.icon(
            onPressed: _write,
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('Tulis ulasan'),
          )
        else if (summary.reviewMessage.isNotEmpty)
          Text(summary.reviewMessage, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _openAll,
          child: Text(
            summary.jumlah > 0 ? 'Lihat semua ulasan (${summary.jumlah})' : 'Buka halaman ulasan',
          ),
        ),
      ],
    ]);
  }
}

/// Halaman penuh daftar ulasan: urutkan, tulis, edit, dan hapus ulasan sendiri.
class ReviewsPage extends StatefulWidget {
  final ReviewTarget target;

  const ReviewsPage({super.key, required this.target});

  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  static const _sorts = {'terbaru': 'Terbaru', 'rating': 'Rating tertinggi'};

  ReviewSummary? _summary;
  String _sort = 'terbaru';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _snack(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _load() async {
    final request = context.read<CookieRequest>();
    if (!_loading) setState(() => _loading = true);
    try {
      final summary = await fetchReviews(request, widget.target, sort: _sort);
      if (mounted) {
        setState(() {
          _summary = summary;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = _loadErrorMessage(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  void _changeSort(String sort) {
    if (sort == _sort || _loading) return;
    setState(() => _sort = sort);
    _load();
  }

  Future<void> _openForm([Review? review]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ReviewFormPage(target: widget.target, review: review)),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _delete(Review review) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus ulasan?'),
        content: const Text('Ulasanmu akan dihapus permanen dan tidak bisa dikembalikan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Hapus', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final request = context.read<CookieRequest>();
    try {
      final res = await request.post(
        '$baseUrl${ReviewTarget.deletePath(review.id)}',
        <String, String>{},
      );
      if (!mounted) return;
      _snack(ReviewResponse.message(res, 'Ulasan gagal dihapus.'));
      if (ReviewResponse.isOk(res)) _load();
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server. Coba lagi.');
    }
  }

  Widget _body() {
    final summary = _summary;
    if (_loading && summary == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null || summary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.info_outline),
            const SizedBox(height: 12),
            Text(_error ?? 'Ulasan gagal dimuat.', textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Text(widget.target.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          RatingHeader(summary: summary),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final entry in _sorts.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: _sort == entry.key,
                onSelected: (_) => _changeSort(entry.key),
              ),
          ]),
          if (!summary.canReview && summary.reviewMessage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(summary.reviewMessage, style: const TextStyle(color: AppColors.muted)),
          ],
          const Divider(height: 32),
          if (summary.reviews.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'Belum ada ulasan untuk ${widget.target.label} ini.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            )
          else
            for (final review in summary.reviews)
              ReviewTile(
                review: review,
                onEdit: () => _openForm(review),
                onDelete: () => _delete(review),
              ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canReview = _summary?.canReview ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Ulasan')),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _body()),
      ),
      floatingActionButton: canReview
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: AppColors.ink,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Tulis ulasan'),
            )
          : null,
    );
  }
}
