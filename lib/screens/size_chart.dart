import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/store.dart';
import '../theme.dart';

/// Modul Profil Toko & Size Chart — daftar size chart per brand.
/// GET  /toko/api/size-chart/?brand=
/// POST `/toko/api/size-chart/<id>/hapus/`
/// Seller bisa menambah size chart; edit/hapus hanya untuk size chart buatannya sendiri.
class SizeChartPage extends StatefulWidget {
  const SizeChartPage({super.key});

  @override
  State<SizeChartPage> createState() => _SizeChartPageState();
}

class _SizeChartPageState extends State<SizeChartPage> {
  List<SizeChart> _charts = [];
  List<String> _brands = [];
  String _brand = '';
  bool _canCreate = false;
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
    final url = Uri.parse('$baseUrl/toko/api/size-chart/').replace(
      queryParameters: _brand.isEmpty ? null : {'brand': _brand},
    );
    try {
      final res = await request.get(url.toString());
      if (!mounted) return;
      if (isOk(res)) {
        final brands = asStringList(res['brands']);
        // Brand yang difilter bisa hilang kalau baris terakhirnya dihapus -> tampilkan semua brand.
        final lostBrand = _brand.isNotEmpty && !brands.contains(_brand);
        setState(() {
          _charts = asMapList(res['size_charts']).map(SizeChart.fromJson).toList();
          _brands = brands;
          _canCreate = res['can_create'] == true;
          if (lostBrand) _brand = '';
        });
        if (lostBrand) {
          await _load();
          return;
        }
      } else {
        setState(() => _error = apiMessage(res, 'Size chart gagal dimuat.'));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak bisa terhubung ke server.');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openForm([SizeChart? chart]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SizeChartFormPage(chart: chart)),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _delete(SizeChart chart) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus size chart ${chart.brand} ${chart.size}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final request = context.read<CookieRequest>();
    try {
      final res = await request.post('$baseUrl/toko/api/size-chart/${chart.id}/hapus/', <String, String>{});
      if (!mounted) return;
      _snack(apiMessage(res, 'Size chart gagal dihapus.'));
      if (isOk(res)) _load();
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    }
  }

  /// Kelompokkan baris per brand (urutan dari server sudah brand -> size).
  Map<String, List<SizeChart>> _grouped() {
    final groups = <String, List<SizeChart>>{};
    for (final chart in _charts) {
      groups.putIfAbsent(chart.brand, () => []).add(chart);
    }
    return groups;
  }

  Widget _brandTable(String brand, List<SizeChart> rows) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(brand, style: GoogleFonts.archivo(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 24,
              columns: const [
                DataColumn(label: Text('Size')),
                DataColumn(label: Text('Lingkar dada'), numeric: true),
                DataColumn(label: Text('Panjang'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(cells: [
                    DataCell(Text(row.size)),
                    DataCell(Text('${row.chestCm} cm')),
                    DataCell(Text('${row.lengthCm} cm')),
                    DataCell(
                      row.canManage
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _openForm(row),
                              ),
                              IconButton(
                                tooltip: 'Hapus',
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () => _delete(row),
                              ),
                            ])
                          : const SizedBox.shrink(),
                    ),
                  ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _body() {
    if (_loading && _charts.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          TextButton(onPressed: _load, child: const Text('Coba lagi')),
        ]),
      );
    }
    final groups = _grouped();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Bandingkan ukuran baju preloved dengan ukuran asli brand-nya sebelum membeli.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (_brands.isNotEmpty)
            DropdownButtonFormField<String>(
              // Key berubah saat daftar brand berubah supaya dropdown dibuat ulang.
              key: ValueKey('brand-$_brand-${_brands.join('|')}'),
              initialValue: _brand,
              decoration: const InputDecoration(labelText: 'Brand'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Semua brand')),
                for (final b in _brands) DropdownMenuItem(value: b, child: Text(b)),
              ],
              onChanged: (value) {
                setState(() => _brand = value ?? '');
                _load();
              },
            ),
          const SizedBox(height: 16),
          if (groups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Text('Belum ada size chart.', textAlign: TextAlign.center),
            )
          else
            for (final entry in groups.entries) _brandTable(entry.key, entry.value),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Size Chart per Brand')),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _body()),
      ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: AppColors.ink,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Tambah size chart'),
            )
          : null,
    );
  }
}

/// Form tambah/edit satu baris size chart.
/// Tambah: POST /toko/api/size-chart/tambah/   Edit: POST `/toko/api/size-chart/<id>/edit/`
class SizeChartFormPage extends StatefulWidget {
  final SizeChart? chart;

  const SizeChartFormPage({super.key, this.chart});

  @override
  State<SizeChartFormPage> createState() => _SizeChartFormPageState();
}

class _SizeChartFormPageState extends State<SizeChartFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _brand = TextEditingController();
  final _size = TextEditingController();
  final _chest = TextEditingController();
  final _length = TextEditingController();
  Map<String, String> _serverErrors = {};
  bool _saving = false;

  bool get _isEdit => widget.chart != null;

  @override
  void initState() {
    super.initState();
    final chart = widget.chart;
    if (chart != null) {
      _brand.text = chart.brand;
      _size.text = chart.size;
      _chest.text = chart.chestCm.toString();
      _length.text = chart.lengthCm.toString();
    }
  }

  @override
  void dispose() {
    _brand.dispose();
    _size.dispose();
    _chest.dispose();
    _length.dispose();
    super.dispose();
  }

  String? Function(String?) _range(String label, int min, int max) => (value) {
        final number = int.tryParse(value?.trim() ?? '');
        if (number == null) return '$label wajib diisi dengan angka.';
        if (number < min || number > max) return '$label harus antara $min dan $max cm.';
        return null;
      };

  Future<void> _submit() async {
    setState(() => _serverErrors = {});
    if (_formKey.currentState?.validate() != true) return;
    final request = context.read<CookieRequest>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final url = _isEdit
        ? '$baseUrl/toko/api/size-chart/${widget.chart!.id}/edit/'
        : '$baseUrl/toko/api/size-chart/tambah/';
    setState(() => _saving = true);
    try {
      final res = await request.post(url, {
        'brand': _brand.text.trim(),
        'size': _size.text.trim(),
        'chest_cm': _chest.text.trim(),
        'length_cm': _length.text.trim(),
      });
      if (!mounted) return;
      if (isOk(res)) {
        messenger.showSnackBar(SnackBar(content: Text(apiMessage(res, 'Size chart tersimpan.'))));
        navigator.pop(true);
        return;
      }
      setState(() => _serverErrors = fieldErrors(res));
      messenger.showSnackBar(SnackBar(
        content: Text(asMap(res)['message']?.toString() ?? 'Size chart gagal disimpan.'),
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
    String errorKey,
    String? Function(String?) validator, {
    String? hint,
    int? maxLength,
    bool number = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLength: maxLength,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: InputDecoration(labelText: label, hintText: hint, errorText: _serverErrors[errorKey]),
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Size Chart' : 'Tambah Size Chart')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _field(_brand, 'Brand', 'brand',
                    (v) => (v == null || v.trim().isEmpty) ? 'Brand wajib diisi.' : null,
                    hint: 'Contoh: Uniqlo', maxLength: 60),
                _field(_size, 'Size', 'size',
                    (v) => (v == null || v.trim().isEmpty) ? 'Size wajib diisi.' : null,
                    hint: 'Contoh: M', maxLength: 10),
                _field(_chest, 'Lingkar dada (cm)', 'chest_cm', _range('Lingkar dada', 30, 250),
                    hint: '30 - 250', number: true),
                _field(_length, 'Panjang (cm)', 'length_cm', _range('Panjang', 20, 200),
                    hint: '20 - 200', number: true),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Menyimpan...' : (_isEdit ? 'Simpan perubahan' : 'Tambah')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
