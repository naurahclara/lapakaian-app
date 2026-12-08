import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/review.dart';
import '../theme.dart';

/// Modul Ulasan — form tulis/edit ulasan.
/// Tulis: POST `/ulasan/api/produk/<id>/tambah/`  atau  `/ulasan/api/toko/<username>/tambah/`
/// Edit : POST `/ulasan/api/<review_id>/edit/`
/// Halaman ini mengembalikan `true` lewat Navigator.pop kalau ulasan tersimpan.
class ReviewFormPage extends StatefulWidget {
  final ReviewTarget target;

  /// null = tulis ulasan baru, terisi = edit ulasan tersebut.
  final Review? review;

  const ReviewFormPage({super.key, required this.target, this.review});

  @override
  State<ReviewFormPage> createState() => _ReviewFormPageState();
}

class _ReviewFormPageState extends State<ReviewFormPage> {
  static const _ratingLabels = {
    1: 'Sangat buruk',
    2: 'Buruk',
    3: 'Cukup',
    4: 'Baik',
    5: 'Sangat baik',
  };

  final _formKey = GlobalKey<FormState>();
  final _komentar = TextEditingController();
  int _rating = 0;
  Map<String, String> _serverErrors = {};
  bool _saving = false;

  bool get _isEdit => widget.review != null;

  @override
  void initState() {
    super.initState();
    final review = widget.review;
    if (review != null) {
      _rating = review.rating;
      _komentar.text = review.komentar;
    }
  }

  @override
  void dispose() {
    _komentar.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _serverErrors = {});
    final formValid = _formKey.currentState?.validate() == true;
    if (_rating < 1) {
      setState(() => _serverErrors = {'rating': 'Pilih rating 1 sampai 5.'});
      return;
    }
    if (!formValid) return;

    final request = context.read<CookieRequest>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final path = _isEdit ? ReviewTarget.editPath(widget.review!.id) : widget.target.createPath;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final res = await request.post('$baseUrl$path', {
        'rating': _rating.toString(),
        'komentar': _komentar.text.trim(),
      });
      if (!mounted) return;
      if (ReviewResponse.isOk(res)) {
        messenger.showSnackBar(
          SnackBar(content: Text(ReviewResponse.message(res, 'Ulasan tersimpan.'))),
        );
        navigator.pop(true);
        return;
      }
      setState(() => _serverErrors = ReviewResponse.fieldErrors(res));
      messenger.showSnackBar(SnackBar(
        content: Text(ReviewResponse.message(res, 'Ulasan gagal disimpan.')),
      ));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Tidak bisa terhubung ke server. Coba lagi.')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingError = _serverErrors['rating'];
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Ulasan' : 'Tulis Ulasan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Ulasan ${widget.target.label}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                Text(widget.target.title, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 24),
                // Bagian rating dibungkus satu Column: kalau pesan error rating muncul/hilang,
                // posisi item di ListView tidak bergeser sehingga state field komentar
                // (termasuk pesan validasinya) tidak ikut dibuang.
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Rating', style: theme.textTheme.labelLarge),
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        key: ValueKey('rating-$i'),
                        tooltip: '$i bintang',
                        onPressed: _saving ? null : () => setState(() => _rating = i),
                        icon: Icon(
                          i <= _rating ? Icons.star : Icons.star_border,
                          size: 32,
                          color: AppColors.ink,
                        ),
                      ),
                  ]),
                  Text(
                    _rating == 0 ? 'Ketuk bintang untuk memberi rating.' : _ratingLabels[_rating]!,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  if (ratingError != null) ...[
                    const SizedBox(height: 4),
                    Text(ratingError, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                ]),
                const SizedBox(height: 24),
                Text('Komentar', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _komentar,
                  enabled: !_saving,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    hintText: 'Ceritakan pengalamanmu dengan ${widget.target.label} ini...',
                    errorText: _serverErrors['komentar'],
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Komentar tidak boleh kosong.' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(
                    _saving ? 'Mengirim...' : (_isEdit ? 'Simpan perubahan' : 'Kirim ulasan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
