import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/product.dart';

class ProductFormPage extends StatefulWidget {
  final Product? product; // null = tambah listing baru

  const ProductFormPage({super.key, this.product});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _description;
  late final TextEditingController _size;
  late final TextEditingController _price;
  String? _category;
  String? _condition;
  bool _loading = false;
  Map<String, String> _serverErrors = {};

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _brand = TextEditingController(text: p?.brand ?? '');
    _description = TextEditingController(text: p?.description ?? '');
    _size = TextEditingController(text: p?.size ?? '');
    _price = TextEditingController(text: p != null ? '${p.price}' : '');
    _category = p != null && kCategoryChoices.containsKey(p.category)
        ? p.category
        : null;
    _condition = p != null && kConditionChoices.containsKey(p.condition)
        ? p.condition
        : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _description.dispose();
    _size.dispose();
    _price.dispose();
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  String? _fieldError(String field) => _serverErrors[field];

  Future<void> _submit() async {
    setState(() => _serverErrors = {});
    if (_formKey.currentState?.validate() != true) return;

    final request = context.read<CookieRequest>();
    final path = _isEdit
        ? '/listing/api/${widget.product!.id}/edit/'
        : '/listing/api/tambah/';

    setState(() => _loading = true);
    try {
      final res = await request.post('$baseUrl$path', {
        'name': _name.text.trim(),
        'brand': _brand.text.trim(),
        'description': _description.text.trim(),
        'category': _category ?? '',
        'size': _size.text.trim(),
        'condition': _condition ?? '',
        'price': _price.text.trim(),
      });
      if (!mounted) return;

      if (res['status'] == true) {
        final product = Product.fromJson(
          Map<String, dynamic>.from(res['product'] as Map),
        );
        Navigator.of(context).pop(product);
      } else {
        setState(() => _serverErrors = _parseErrors(res['errors']));
        _snack(res['message']?.toString() ?? 'Produk gagal disimpan.');
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, String> _parseErrors(dynamic errors) {
    if (errors is! Map) return {};
    final result = <String, String>{};
    for (final entry in errors.entries) {
      final value = entry.value;
      String message = '';
      if (value is List && value.isNotEmpty) {
        final first = value.first;
        message = first is Map
            ? first['message']?.toString() ?? ''
            : first.toString();
      } else if (value != null) {
        message = value.toString();
      }
      if (message.isNotEmpty) result[entry.key.toString()] = message;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Listing' : 'Tambah Listing'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Nama produk',
                        hintText: 'Contoh: Linen blazer krem',
                        errorText: _fieldError('name'),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Nama produk wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _brand,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Brand',
                        hintText: 'Contoh: Uniqlo',
                        errorText: _fieldError('brand'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Deskripsi',
                        hintText:
                            'Ceritakan kondisi, bahan, dan ukuran asli produk.',
                        errorText: _fieldError('description'),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Deskripsi wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        errorText: _fieldError('category'),
                      ),
                      items: kCategoryChoices.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => _category = value),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Pilih kategori.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _size,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Size',
                        hintText: 'Contoh: M, L, atau All Size',
                        errorText: _fieldError('size'),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Size wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _condition,
                      decoration: InputDecoration(
                        labelText: 'Kondisi',
                        errorText: _fieldError('condition'),
                      ),
                      items: kConditionChoices.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => _condition = value),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Pilih kondisi.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Harga',
                        hintText: 'Contoh: 85000',
                        errorText: _fieldError('price'),
                      ),
                      validator: (value) {
                        final price = int.tryParse(value?.trim() ?? '');
                        if (price == null || price <= 0) {
                          return 'Harga produk harus lebih besar dari 0.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: Text(
                  _loading
                      ? 'Menyimpan...'
                      : (_isEdit ? 'Simpan perubahan' : 'Tambah listing'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
