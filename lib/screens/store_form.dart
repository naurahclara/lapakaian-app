import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/store.dart';
import '../theme.dart';

/// Modul Profil Toko — form buka toko / edit profil toko.
/// Buka: POST /toko/api/buka/      Edit: POST `/toko/api/<username>/edit/`
/// Halaman ditutup dengan hasil `true` kalau berhasil disimpan.
class StoreFormPage extends StatefulWidget {
  /// null = buka toko baru, terisi = edit toko tersebut.
  final Store? store;

  const StoreFormPage({super.key, this.store});

  @override
  State<StoreFormPage> createState() => _StoreFormPageState();
}

class _StoreFormPageState extends State<StoreFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _description = TextEditingController();
  final _whatsapp = TextEditingController();
  Map<String, String> _serverErrors = {};
  bool _saving = false;

  bool get _isEdit => widget.store != null;

  @override
  void initState() {
    super.initState();
    final store = widget.store;
    if (store != null) {
      _name.text = store.name;
      _city.text = store.city;
      _description.text = store.description;
      _whatsapp.text = store.whatsappNumber ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _description.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  /// Sama seperti validasi Django: buang spasi/strip/+, lalu harus 08… atau 628… (10-14 digit).
  String? _validateWhatsapp(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'No. WhatsApp wajib diisi.';
    if (!RegExp(r'^(08|628)\d{7,11}$').hasMatch(digits)) {
      return 'Nomor WhatsApp harus diawali 08 atau 62 dan berisi 10-14 digit angka.';
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = {});
    if (_formKey.currentState?.validate() != true) return;
    final request = context.read<CookieRequest>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final url = _isEdit
        ? '$baseUrl/toko/api/${Uri.encodeComponent(widget.store!.username)}/edit/'
        : '$baseUrl/toko/api/buka/';
    setState(() => _saving = true);
    try {
      final res = await request.post(url, {
        'name': _name.text.trim(),
        'city': _city.text.trim(),
        'description': _description.text.trim(),
        'whatsapp_number': _whatsapp.text.trim(),
      });
      if (!mounted) return;
      if (isOk(res)) {
        messenger.showSnackBar(SnackBar(content: Text(apiMessage(res, 'Profil toko tersimpan.'))));
        navigator.pop(true);
        return;
      }
      setState(() => _serverErrors = fieldErrors(res));
      messenger.showSnackBar(SnackBar(
        content: Text(asMap(res)['message']?.toString() ?? 'Profil toko gagal disimpan.'),
      ));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('Tidak bisa terhubung ke server.')));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String errorKey, {
    String? hint,
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? helper,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          errorText: _serverErrors[errorKey],
        ),
        validator: validator,
      ),
    );
  }

  String? _required(String? value, String message) =>
      (value == null || value.trim().isEmpty) ? message : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Profil Toko' : 'Buka Toko')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  _isEdit ? 'Edit profil toko' : 'Buka toko gratis',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _isEdit
                      ? 'Perbarui informasi yang dilihat pembeli di halaman tokomu.'
                      : 'Setelah toko dibuka, mode seller aktif dan kamu bisa menambah listing.',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                _field(_name, 'Nama toko', 'name',
                    hint: 'Contoh: Rara Preloved',
                    maxLength: 80,
                    validator: (v) => _required(v, 'Nama toko wajib diisi.')),
                _field(_city, 'Kota', 'city',
                    hint: 'Contoh: Jakarta Selatan',
                    maxLength: 80,
                    validator: (v) => _required(v, 'Kota wajib diisi.')),
                _field(_description, 'Deskripsi (opsional)', 'description',
                    hint: 'Barang apa yang biasanya kamu jual?', maxLength: 300, maxLines: 3),
                _field(_whatsapp, 'No. WhatsApp', 'whatsapp_number',
                    hint: '0812 3456 7890',
                    maxLength: 20,
                    keyboardType: TextInputType.phone,
                    helper: 'Hanya terlihat oleh pengguna yang sudah masuk.',
                    validator: _validateWhatsapp),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Menyimpan...' : (_isEdit ? 'Simpan perubahan' : 'Buka toko')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
