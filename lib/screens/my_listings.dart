import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/product.dart';
import '../theme.dart';
import 'product_detail.dart';
import 'product_form.dart';

/// "My Listings": seller-only CRUD over the seller's own products, with
/// delete/mark-sold/mark-active applied via AJAX (no page reload/refetch).
class MyListingsPage extends StatefulWidget {
  final VoidCallback? onBecomeSeller;

  const MyListingsPage({super.key, this.onBecomeSeller});

  @override
  State<MyListingsPage> createState() => _MyListingsPageState();
}

class _MyListingsPageState extends State<MyListingsPage> {
  List<Product> _products = [];
  Map<String, int> _counts = const {'semua': 0, 'active': 0, 'sold': 0};
  String _status = '';
  String _category = '';
  bool _loading = true;
  bool _busyId = false;
  String? _error;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _load() async {
    final request = context.read<CookieRequest>();
    setState(() {
      _loading = true;
      _error = null;
      _errorCode = null;
    });
    final params = <String, String>{
      if (_status.isNotEmpty) 'status': _status,
      if (_category.isNotEmpty) 'category': _category,
    };
    final uri = Uri.parse('$baseUrl/listing/api/mine/')
        .replace(queryParameters: params.isEmpty ? null : params);
    try {
      final res = await request.get(uri.toString());
      if (!mounted) return;
      if (res['status'] == true) {
        setState(() {
          _products = (res['products'] as List)
              .map((e) => Product.fromJson(e as Map<String, dynamic>))
              .toList();
          _counts = Map<String, int>.from(
            (res['counts'] as Map).map((k, v) => MapEntry(k.toString(), v as int)),
          );
        });
      } else {
        setState(() {
          _error = res['message']?.toString() ?? 'Gagal memuat listing.';
          _errorCode = res['code']?.toString();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addProduct() async {
    final created = await Navigator.of(context).push<Product>(
      MaterialPageRoute(builder: (_) => const ProductFormPage()),
    );
    if (created != null && mounted) {
      _snack('Produk berhasil ditambahkan!');
      _load();
    }
  }

  Future<void> _editProduct(Product product) async {
    final updated = await Navigator.of(context).push<Product>(
      MaterialPageRoute(builder: (_) => ProductFormPage(product: product)),
    );
    if (updated != null && mounted) {
      _snack('Produk berhasil diperbarui!');
      setState(() {
        final index = _products.indexWhere((p) => p.id == updated.id);
        if (index != -1) _products[index] = updated;
      });
    }
  }

  Future<void> _openDetail(Product product) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailPage(productId: product.id)),
    );
    // Reload unconditionally: edit/mark-sold/mark-active on the detail page
    // can also be left via the AppBar back button, which carries no result.
    if (mounted) _load();
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus listing?'),
        content: Text('"${product.name}" akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final request = context.read<CookieRequest>();
    setState(() => _busyId = true);
    try {
      final res = await request.post('$baseUrl/listing/api/${product.id}/hapus/', {});
      if (!mounted) return;
      if (res['status'] == true) {
        setState(() {
          _products.removeWhere((p) => p.id == product.id);
          if (res['counts'] is Map) {
            _counts = Map<String, int>.from(
              (res['counts'] as Map).map((k, v) => MapEntry(k.toString(), v as int)),
            );
          }
        });
        _snack(res['message']?.toString() ?? 'Produk berhasil dihapus.');
      } else {
        _snack(res['message']?.toString() ?? 'Produk gagal dihapus.');
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busyId = false);
    }
  }

  Future<void> _toggleStatus(Product product) async {
    final action = product.isSold ? 'aktif' : 'terjual';
    final request = context.read<CookieRequest>();
    setState(() => _busyId = true);
    try {
      final res = await request.post('$baseUrl/listing/api/${product.id}/$action/', {});
      if (!mounted) return;
      if (res['status'] == true) {
        setState(() {
          final index = _products.indexWhere((p) => p.id == product.id);
          if (index != -1) {
            final newStatus = res['product_status']?.toString() ?? product.status;
            if (_status.isNotEmpty && newStatus != _status) {
              // No longer matches the active filter: drop it from view.
              _products.removeAt(index);
            } else {
              _products[index] = _withStatus(
                product,
                newStatus,
                res['status_display']?.toString() ?? '',
              );
            }
          }
          if (res['counts'] is Map) {
            _counts = Map<String, int>.from(
              (res['counts'] as Map).map((k, v) => MapEntry(k.toString(), v as int)),
            );
          }
        });
        _snack(res['message']?.toString() ?? 'Status produk diperbarui.');
      } else {
        _snack(res['message']?.toString() ?? 'Status produk gagal diperbarui.');
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _busyId = false);
    }
  }

  Product _withStatus(Product p, String status, String statusDisplay) => Product(
        id: p.id,
        name: p.name,
        brand: p.brand,
        size: p.size,
        priceDisplay: p.priceDisplay,
        imageUrl: p.imageUrl,
        description: p.description,
        category: p.category,
        categoryDisplay: p.categoryDisplay,
        condition: p.condition,
        conditionDisplay: p.conditionDisplay,
        price: p.price,
        status: status,
        statusDisplay: statusDisplay.isEmpty ? p.statusDisplay : statusDisplay,
        images: p.images,
        detailUrl: p.detailUrl,
        storeUrl: p.storeUrl,
        seller: p.seller,
        createdAt: p.createdAt,
        updatedAt: p.updatedAt,
      );

  Widget _filters() {
    final statusChips = <MapEntry<String, String>>[
      const MapEntry('', 'Semua'),
      ...kStatusChoices.entries,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: statusChips.map((entry) {
            final count = entry.key.isEmpty
                ? _counts['semua'] ?? 0
                : _counts[entry.key] ?? 0;
            return ChoiceChip(
              label: Text('${entry.value} ($count)'),
              selected: _status == entry.key,
              onSelected: (_) {
                setState(() => _status = entry.key);
                _load();
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: [
            const DropdownMenuItem(value: '', child: Text('Semua kategori')),
            ...kCategoryChoices.entries
                .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))),
          ],
          onChanged: (value) {
            setState(() => _category = value ?? '');
            _load();
          },
        ),
      ],
    );
  }

  Widget _listingTile(Product product) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(product),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: product.imageUrl == null
                      ? const ColoredBox(
                          color: AppColors.border,
                          child: Icon(Icons.checkroom, color: AppColors.hint),
                        )
                      : Image.network(
                          '$baseUrl${product.imageUrl}',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => const ColoredBox(
                            color: AppColors.border,
                            child: Icon(Icons.checkroom, color: AppColors.hint),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.archivo(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(product.statusDisplay.isEmpty
                              ? (kStatusChoices[product.status] ?? product.status)
                              : product.statusDisplay),
                          backgroundColor:
                              product.isSold ? AppColors.border : Colors.white,
                          side: const BorderSide(color: AppColors.border),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(product.priceDisplay,
                        style: GoogleFonts.archivo(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: _busyId ? null : () => _editProduct(product),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit'),
                        ),
                        TextButton.icon(
                          onPressed: _busyId ? null : () => _toggleStatus(product),
                          icon: Icon(
                              product.isSold ? Icons.undo : Icons.sell_outlined,
                              size: 18),
                          label: Text(product.isSold ? 'Aktifkan' : 'Tandai terjual'),
                        ),
                        TextButton.icon(
                          onPressed: _busyId ? null : () => _deleteProduct(product),
                          style: TextButton.styleFrom(foregroundColor: Colors.red),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_errorCode == 'not_seller') {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.storefront_outlined, size: 48, color: AppColors.hint),
            const SizedBox(height: 12),
            Text(_error ?? 'Halaman ini hanya bisa diakses oleh seller.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (widget.onBecomeSeller != null)
              FilledButton(
                onPressed: widget.onBecomeSeller,
                child: const Text('Jadi seller'),
              ),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _filters(),
          const SizedBox(height: 16),
          if (_products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text('Belum ada listing untuk filter ini.')),
            )
          else
            ..._products.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _listingTile(p),
                )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Listing Saya')),
      floatingActionButton: _errorCode == 'not_seller'
          ? null
          : FloatingActionButton.extended(
              onPressed: _addProduct,
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: _body(),
        ),
      ),
    );
  }
}
