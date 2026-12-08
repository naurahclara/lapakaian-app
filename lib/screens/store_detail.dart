import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/store.dart';
import '../product_card.dart';
import '../theme.dart';
import 'product_detail.dart';
import 'reviews.dart';
import 'store_form.dart';

/// Modul Profil Toko — halaman profil satu toko.
/// GET  `/toko/api/<username>/`                 profil toko
/// GET  `/toko/api/<username>/produk/?status=`  produk di toko (semua/tersedia/terjual)
/// POST `/toko/api/<username>/tutup/`           tutup toko (khusus pemilik)
/// Kalau toko ditutup, halaman ditutup dengan hasil `true`.
class StoreDetailPage extends StatefulWidget {
  final String username;

  const StoreDetailPage({super.key, required this.username});

  @override
  State<StoreDetailPage> createState() => _StoreDetailPageState();
}

class _StoreDetailPageState extends State<StoreDetailPage> {
  static const _tabs = {'semua': 'Semua', 'tersedia': 'Tersedia', 'terjual': 'Terjual'};

  Store? _store;
  List<Product> _products = [];
  String _tab = 'semua';
  bool _loading = true;
  bool _loadingProducts = false;
  bool _busy = false;
  String? _error;

  String get _encodedUsername => Uri.encodeComponent(widget.username);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _snack(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _load() async {
    final request = context.read<CookieRequest>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await request.get('$baseUrl/toko/api/$_encodedUsername/');
      if (!mounted) return;
      if (isOk(res)) {
        setState(() => _store = Store.fromJson(asMap(res['store'])));
        await _loadProducts();
      } else {
        setState(() => _error = apiMessage(res, 'Toko tidak ditemukan.'));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa terhubung ke server.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadProducts() async {
    final request = context.read<CookieRequest>();
    setState(() => _loadingProducts = true);
    final url = Uri.parse('$baseUrl/toko/api/$_encodedUsername/produk/')
        .replace(queryParameters: {'status': _tab});
    try {
      final res = await request.get(url.toString());
      if (!mounted) return;
      if (isOk(res)) {
        setState(() => _products = asMapList(res['products']).map(Product.fromJson).toList());
      } else {
        _snack(apiMessage(res, 'Produk toko gagal dimuat.'));
      }
    } catch (_) {
      if (mounted) _snack('Produk toko gagal dimuat.');
    }
    if (mounted) setState(() => _loadingProducts = false);
  }

  Future<void> _edit(Store store) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => StoreFormPage(store: store)),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _close(Store store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tutup ${store.name}?'),
        content: const Text(
          'Profil toko akan dihapus dan status seller dinonaktifkan. '
          'Listing tetap tersimpan, tetapi tidak tampil di katalog.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, tutup toko')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final request = context.read<CookieRequest>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final res = await request.post('$baseUrl/toko/api/$_encodedUsername/tutup/', <String, String>{});
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(apiMessage(res, 'Toko gagal ditutup.'))));
      if (isOk(res)) {
        navigator.pop(true);
        return;
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openProduct(Product product) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailPage(productId: product.id)),
    );
    if (mounted) _load();
  }

  Widget _header(Store store) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.ink,
              child: Text(
                store.initial,
                style: GoogleFonts.archivo(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(store.name, style: GoogleFonts.archivo(fontSize: 20, fontWeight: FontWeight.w700)),
                Text('@${store.username}', style: const TextStyle(color: AppColors.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Wrap(spacing: 16, runSpacing: 4, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.location_on_outlined, size: 18, color: AppColors.muted),
              const SizedBox(width: 4),
              Text(store.city),
            ]),
            if (store.joinedDisplay.isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.muted),
                const SizedBox(width: 4),
                Text('Sejak ${store.joinedDisplay}'),
              ]),
          ]),
          const SizedBox(height: 12),
          Text(store.description.isEmpty
              ? 'Pemilik belum menambahkan deskripsi toko.'
              : store.description),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Chip(label: Text('${store.availableProducts} tersedia')),
            Chip(label: Text('${store.soldProducts} terjual')),
          ]),
          const SizedBox(height: 8),
          _whatsapp(store),
          if (store.isOwner) ...[
            const Divider(height: 32),
            FilledButton.icon(
              onPressed: _busy ? null : () => _edit(store),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profil toko'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _busy ? null : () => _close(store),
              icon: const Icon(Icons.store_mall_directory_outlined),
              label: const Text('Tutup toko'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _whatsapp(Store store) {
    final number = store.whatsappNumber;
    if (number == null || number.isEmpty) {
      return const Text(
        'Masuk untuk melihat nomor WhatsApp penjual.',
        style: TextStyle(color: AppColors.muted),
      );
    }
    return Row(children: [
      const Icon(Icons.chat_outlined, size: 18),
      const SizedBox(width: 6),
      Expanded(child: Text('WhatsApp: $number')),
      TextButton(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: number));
          if (mounted) _snack('Nomor WhatsApp disalin.');
        },
        child: const Text('Salin'),
      ),
    ]);
  }

  Widget _productsSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Produk', style: GoogleFonts.archivo(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (final entry in _tabs.entries)
          ChoiceChip(
            label: Text(entry.value),
            selected: _tab == entry.key,
            onSelected: (_) {
              setState(() => _tab = entry.key);
              _loadProducts();
            },
          ),
      ]),
      const SizedBox(height: 12),
      if (_loadingProducts)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_products.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('Belum ada produk di bagian ini.', textAlign: TextAlign.center),
        )
      else
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 560 ? 3 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _products.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.62,
            ),
            itemBuilder: (context, i) => ProductCard(
              product: _products[i],
              onTap: () => _openProduct(_products[i]),
            ),
          );
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    final store = _store;
    if (_loading && store == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null || store == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.storefront_outlined, size: 48),
            const SizedBox(height: 12),
            Text(_error ?? 'Toko tidak ditemukan.', textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ]),
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _header(store),
            const SizedBox(height: 24),
            _productsSection(),
            const Divider(height: 48),
            ReviewsPreview(
              key: ValueKey('ulasan-toko-${store.username}'),
              target: ReviewTarget.store(store.username, store.name),
            ),
            const SizedBox(height: 24),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Toko')),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: body),
      ),
    );
  }
}
