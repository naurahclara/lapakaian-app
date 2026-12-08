import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/product.dart';
import '../theme.dart';
import 'product_form.dart';

class ProductDetailPage extends StatefulWidget {
  final int productId;

  const ProductDetailPage({super.key, required this.productId});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late Future<void> _future;
  Product? _product;
  bool _isOwner = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _load() async {
    final request = context.read<CookieRequest>();
    try {
      final res =
          await request.get('$baseUrl/listing/api/${widget.productId}/');
      if (res['status'] == true) {
        _product = Product.fromJson(Map<String, dynamic>.from(res['product'] as Map));
        _isOwner = res['is_owner'] == true;
      } else {
        _error = res['message']?.toString() ?? 'Produk tidak ditemukan.';
      }
    } catch (_) {
      _error = 'Tidak bisa terhubung ke server.';
    }
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<Product>(
      MaterialPageRoute(builder: (_) => ProductFormPage(product: _product)),
    );
    if (updated != null && mounted) {
      setState(() => _product = updated);
      _snack('Produk berhasil diperbarui!');
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus listing?'),
        content: Text('"${_product!.name}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final request = context.read<CookieRequest>();
    setState(() => _busy = true);
    try {
      final res = await request
          .post('$baseUrl/listing/api/${_product!.id}/hapus/', {});
      if (!mounted) return;
      if (res['status'] == true) {
        Navigator.of(context).pop();
      } else {
        _snack(res['message']?.toString() ?? 'Produk gagal dihapus.');
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleStatus() async {
    final goingToSold = !_product!.isSold;
    final action = goingToSold ? 'terjual' : 'aktif';
    final request = context.read<CookieRequest>();
    setState(() => _busy = true);
    try {
      final res = await request
          .post('$baseUrl/listing/api/${_product!.id}/$action/', {});
      if (!mounted) return;
      if (res['status'] == true) {
        setState(() {
          _product = Product(
            id: _product!.id,
            name: _product!.name,
            brand: _product!.brand,
            size: _product!.size,
            priceDisplay: _product!.priceDisplay,
            imageUrl: _product!.imageUrl,
            description: _product!.description,
            category: _product!.category,
            categoryDisplay: _product!.categoryDisplay,
            condition: _product!.condition,
            conditionDisplay: _product!.conditionDisplay,
            price: _product!.price,
            status: res['product_status']?.toString() ?? _product!.status,
            statusDisplay:
                res['status_display']?.toString() ?? _product!.statusDisplay,
            images: _product!.images,
            detailUrl: _product!.detailUrl,
            storeUrl: _product!.storeUrl,
            seller: _product!.seller,
            createdAt: _product!.createdAt,
            updatedAt: _product!.updatedAt,
          );
        });
        _snack(res['message']?.toString() ?? 'Status produk diperbarui.');
      } else {
        _snack(res['message']?.toString() ?? 'Status produk gagal diperbarui.');
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _imageArea() {
    final images = _product!.images;
    if (images.isEmpty) {
      return const ColoredBox(
        color: AppColors.border,
        child: Center(child: Icon(Icons.checkroom, color: AppColors.hint, size: 64)),
      );
    }
    return PageView(
      children: images
          .map((img) => Image.network(
                '$baseUrl${img.url}',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => const ColoredBox(
                  color: AppColors.border,
                  child: Center(
                    child: Icon(Icons.checkroom, color: AppColors.hint, size: 64),
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _content() {
    final p = _product!;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: AspectRatio(aspectRatio: 1, child: _imageArea()),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(p.name, style: Theme.of(context).textTheme.headlineMedium),
                  ),
                  Chip(
                    label: Text(p.statusDisplay.isEmpty
                        ? (kStatusChoices[p.status] ?? p.status)
                        : p.statusDisplay),
                    backgroundColor: p.isSold ? AppColors.border : Colors.white,
                    side: const BorderSide(color: AppColors.border),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [p.brand, p.categoryDisplay, 'Size ${p.size}']
                    .where((e) => e.isNotEmpty)
                    .join(' · '),
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              Text(p.priceDisplay,
                  style: GoogleFonts.archivo(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Kondisi: ${p.conditionDisplay.isEmpty ? (kConditionChoices[p.condition] ?? p.condition) : p.conditionDisplay}'),
              const SizedBox(height: 16),
              Text('Deskripsi', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Text(p.description.isEmpty ? 'Belum ada deskripsi.' : p.description),
              const SizedBox(height: 16),
              Text('Dijual oleh @${p.seller}', style: const TextStyle(color: AppColors.muted)),
              if (_isOwner) ...[
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _delete,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                        ),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _toggleStatus,
                  icon: Icon(p.isSold ? Icons.undo : Icons.sell_outlined),
                  label: Text(p.isSold ? 'Tandai aktif kembali' : 'Tandai terjual'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Produk'), backgroundColor: Colors.transparent),
      body: FutureBuilder<void>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null || _product == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error ?? 'Produk tidak ditemukan.'),
                  TextButton(
                    onPressed: () => setState(() => _future = _load()),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            );
          }
          return Stack(
            children: [
              _content(),
              if (_busy) const Positioned.fill(child: ColoredBox(color: Color(0x33000000))),
            ],
          );
        },
      ),
    );
  }
}
