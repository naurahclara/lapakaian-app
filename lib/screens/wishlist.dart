import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/product.dart';
import '../models/wishlist_item.dart';
import '../theme.dart';
import 'login.dart';
import 'product_detail.dart';

/// Modul Katalog & Wishlist — tombol hati untuk menyimpan/menghapus produk dari wishlist.
/// POST `/wishlist/api/toggle/<product_id>/`  dengan in_wishlist = "true" / "false"
class WishlistButton extends StatefulWidget {
  final int productId;
  final bool initial;

  /// true = ikon hati bulat kecil (untuk kartu produk),
  /// false = tombol lebar (untuk halaman detail produk).
  final bool compact;
  final ValueChanged<bool>? onChanged;

  const WishlistButton({
    super.key,
    required this.productId,
    required this.initial,
    this.compact = true,
    this.onChanged,
  });

  @override
  State<WishlistButton> createState() => _WishlistButtonState();
}

class _WishlistButtonState extends State<WishlistButton> {
  late bool _saved = widget.initial;
  bool _busy = false;

  @override
  void didUpdateWidget(covariant WishlistButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial || oldWidget.productId != widget.productId) {
      _saved = widget.initial;
    }
  }

  Future<void> _toggle() async {
    final request = context.read<CookieRequest>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!request.loggedIn) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Masuk dulu untuk menyimpan baju ke wishlist.'),
        action: SnackBarAction(
          label: 'Masuk',
          onPressed: () => navigator.push(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
      ));
      return;
    }
    final desired = !_saved;
    setState(() => _busy = true);
    try {
      final res = await request.post(
        '$baseUrl/wishlist/api/toggle/${widget.productId}/',
        {'in_wishlist': desired.toString()},
      );
      if (!mounted) return;
      if (isOk(res)) {
        final saved = res['in_wishlist'] == true;
        setState(() => _saved = saved);
        widget.onChanged?.call(saved);
      }
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(apiMessage(res, 'Wishlist gagal diperbarui.'))));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('Tidak bisa terhubung ke server.')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      _saved ? Icons.favorite : Icons.favorite_border,
      color: _saved ? Colors.red : AppColors.ink,
    );
    if (widget.compact) {
      return Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: _saved ? 'Hapus dari wishlist' : 'Simpan ke wishlist',
          visualDensity: VisualDensity.compact,
          onPressed: _busy ? null : _toggle,
          icon: icon,
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: _busy ? null : _toggle,
      icon: icon,
      label: Text(_saved ? 'Tersimpan di wishlist' : 'Simpan ke wishlist'),
    );
  }
}

/// Modul Katalog & Wishlist — halaman wishlist milik user.
/// GET  /wishlist/api/?category=
/// POST `/wishlist/api/<item_id>/catatan/`   dan   `/wishlist/api/<item_id>/hapus/`
class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  List<WishlistItem> _items = [];
  List<Choice> _categories = [];
  String _category = '';
  int _total = 0;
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
    setState(() {
      _loading = true;
      _error = null;
    });
    final url = Uri.parse('$baseUrl/wishlist/api/').replace(
      queryParameters: _category.isEmpty ? null : {'category': _category},
    );
    try {
      final res = await request.get(url.toString());
      if (!mounted) return;
      if (isOk(res)) {
        setState(() {
          _items = asMapList(res['items']).map(WishlistItem.fromJson).toList();
          _categories = Choice.listFrom(res['categories']);
          _total = asInt(res['total']);
        });
      } else {
        setState(() => _error = apiMessage(res, 'Wishlist gagal dimuat.'));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa terhubung ke server.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openDetail(WishlistItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailPage(productId: item.product.id)),
    );
    if (mounted) _load();
  }

  Future<void> _editNote(WishlistItem item) async {
    final controller = TextEditingController(text: item.note);
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catatan wishlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 200,
          decoration: const InputDecoration(hintText: 'Mis. cocok buat kondangan, tunggu gajian'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    // Controller sengaja tidak di-dispose di sini: dialog masih beranimasi saat ditutup.
    if (note == null || !mounted) return;
    final request = context.read<CookieRequest>();
    try {
      final res = await request.post('$baseUrl/wishlist/api/${item.id}/catatan/', {'note': note});
      if (!mounted) return;
      _snack(apiMessage(res, 'Catatan gagal disimpan.'));
      if (isOk(res)) _load();
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    }
  }

  Future<void> _remove(WishlistItem item) async {
    final request = context.read<CookieRequest>();
    try {
      final res = await request.post('$baseUrl/wishlist/api/${item.id}/hapus/', <String, String>{});
      if (!mounted) return;
      _snack(apiMessage(res, 'Item gagal dihapus.'));
      if (isOk(res)) _load();
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    }
  }

  Widget _thumbnail(Product product) {
    final url = product.imageUrl;
    const placeholder = ColoredBox(
      color: AppColors.border,
      child: Center(child: Icon(Icons.checkroom, color: AppColors.hint)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 80,
        height: 80,
        child: url == null
            ? placeholder
            : Image.network(
                mediaUrl(url),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => placeholder,
              ),
      ),
    );
  }

  Widget _itemCard(WishlistItem item) {
    final product = item.product;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: () => _openDetail(item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _thumbnail(product),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.archivo(fontWeight: FontWeight.w600),
                ),
                Text(
                  [product.brand, product.size].where((e) => e.isNotEmpty).join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                Text(product.priceDisplay, style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
                if (product.isSold)
                  const Text('Sudah terjual', style: TextStyle(color: Colors.red, fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  item.note.isEmpty ? 'Belum ada catatan.' : 'Catatan: ${item.note}',
                  style: TextStyle(
                    fontSize: 13,
                    color: item.note.isEmpty ? AppColors.hint : AppColors.ink,
                    fontStyle: item.note.isEmpty ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _editNote(item),
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: Text(item.note.isEmpty ? 'Tambah catatan' : 'Ubah catatan'),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Hapus dari wishlist',
              onPressed: () => _remove(item),
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading && _items.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('$_total baju tersimpan', style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final c in [const Choice('', 'Semua'), ..._categories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c.label),
                    selected: _category == c.value,
                    onSelected: (_) {
                      setState(() => _category = c.value);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Text(
                _total == 0
                    ? 'Wishlist masih kosong. Tekan ikon hati di katalog untuk menyimpan baju favoritmu.'
                    : 'Tidak ada baju di kategori ini.',
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final item in _items) _itemCard(item),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist'), backgroundColor: Colors.transparent),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _body()),
      ),
    );
  }
}
