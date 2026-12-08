import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/store.dart';
import '../theme.dart';
import 'login.dart';
import 'size_chart.dart';
import 'store_detail.dart';
import 'store_form.dart';

/// Modul Profil Toko & Size Chart — tab "Toko".
/// - Toko saya : GET /toko/api/saya/  -> lihat toko sendiri atau buka toko baru
/// - Cari toko : buka profil toko lain berdasarkan username pemiliknya
/// - Size chart: daftar ukuran per brand
class StoreProfilePage extends StatefulWidget {
  const StoreProfilePage({super.key});

  @override
  State<StoreProfilePage> createState() => _StoreProfilePageState();
}

class _StoreProfilePageState extends State<StoreProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();

  /// null = belum dimuat / belum login.
  Map<String, dynamic>? _myStatus;
  bool _loadingMine = false;
  String? _mineError;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _loadMine() async {
    final request = context.read<CookieRequest>();
    if (!request.loggedIn) {
      setState(() => _myStatus = null);
      return;
    }
    setState(() {
      _loadingMine = true;
      _mineError = null;
    });
    try {
      final res = await request.get('$baseUrl/toko/api/saya/');
      if (!mounted) return;
      if (isOk(res)) {
        setState(() => _myStatus = asMap(res));
      } else {
        setState(() => _mineError = apiMessage(res, 'Status toko tidak bisa dimuat.'));
      }
    } catch (_) {
      if (mounted) setState(() => _mineError = 'Tidak bisa terhubung ke server.');
    }
    if (mounted) setState(() => _loadingMine = false);
  }

  Future<void> _login() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginPage()));
    if (mounted) _loadMine();
  }

  Future<void> _openStore(String username) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => StoreDetailPage(username: username)),
    );
    // Toko bisa diedit atau ditutup dari halaman detail.
    if (mounted) _loadMine();
  }

  Future<void> _openStoreForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const StoreFormPage()),
    );
    if (saved == true && mounted) _loadMine();
  }

  void _search() {
    if (_formKey.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();
    final username = _usernameController.text.trim().replaceFirst('@', '');
    _openStore(username);
  }

  Widget _myStoreCard() {
    final request = context.read<CookieRequest>();
    Widget child;
    if (!request.loggedIn) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Masuk untuk melihat atau membuka tokomu.'),
        const SizedBox(height: 12),
        FilledButton(onPressed: _login, child: const Text('Masuk')),
      ]);
    } else if (_loadingMine && _myStatus == null) {
      child = const Center(child: CircularProgressIndicator());
    } else if (_mineError != null) {
      child = Column(children: [
        Text(_mineError!),
        TextButton(onPressed: _loadMine, child: const Text('Coba lagi')),
      ]);
    } else {
      final status = _myStatus ?? <String, dynamic>{};
      final storeJson = status['store'];
      if (status['has_store'] == true && storeJson is Map) {
        final store = Store.fromJson(Map<String, dynamic>.from(storeJson));
        child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: AppColors.ink,
              child: Text(store.initial, style: const TextStyle(color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(store.name, style: GoogleFonts.archivo(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('${store.city} · ${store.availableProducts} produk tersedia',
                    style: const TextStyle(color: AppColors.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _openStore(store.username),
            icon: const Icon(Icons.storefront_outlined),
            label: const Text('Toko saya'),
          ),
        ]);
      } else {
        child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Kamu belum punya toko. Buka toko gratis untuk mulai berjualan.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _openStoreForm,
            icon: const Icon(Icons.add_business_outlined),
            label: const Text('Buka toko'),
          ),
        ]);
      }
    }
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(text, style: GoogleFonts.archivo(fontSize: 18, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Toko'), backgroundColor: Colors.transparent),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: RefreshIndicator(
            onRefresh: _loadMine,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Kenali toko pilihanmu', style: Theme.of(context).textTheme.headlineMedium),
                _sectionTitle('Toko saya'),
                _myStoreCard(),
                _sectionTitle('Cari toko'),
                const Text(
                  'Cari menggunakan username pemilik untuk melihat profil, produk, dan ulasan tokonya.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _usernameController,
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      labelText: 'Username pemilik toko',
                      hintText: 'Masukkan username tanpa @',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (value) => (value == null || value.trim().isEmpty)
                        ? 'Isi username pemilik toko terlebih dahulu.'
                        : null,
                    onFieldSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _search,
                  icon: const Icon(Icons.search),
                  label: const Text('Lihat toko'),
                ),
                _sectionTitle('Size chart'),
                const Text(
                  'Cek ukuran asli tiap brand sebelum membeli baju preloved.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SizeChartPage()),
                  ),
                  icon: const Icon(Icons.straighten),
                  label: const Text('Lihat size chart per brand'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
