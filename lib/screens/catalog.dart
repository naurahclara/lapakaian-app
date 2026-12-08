import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../config.dart';
import '../models/product.dart';
import '../models/wishlist_item.dart';
import '../product_card.dart';
import '../theme.dart';
import 'product_detail.dart';
import 'wishlist.dart';

/// Modul Katalog & Wishlist — halaman katalog.
///
/// Alur data:
/// 1. User mengubah pencarian / kategori / filter  ->  state filter di halaman ini berubah.
/// 2. _load() menyusun query string lalu memanggil
///    GET /katalog/api/?q=&category=&brand=&size=&condition=&min_price=&max_price=&sort=&page=
/// 3. Django (DRF) memfilter produk dan membalas JSON berisi products, options, count, has_next.
/// 4. JSON diubah jadi `List<Product>` lalu ditampilkan sebagai grid ProductCard.
class CatalogPage extends StatefulWidget {
  /// Kategori awal, mis. dari tombol kategori di Beranda ("Atasan").
  final String? category;
  final ValueChanged<String?> onCategoryChanged;

  const CatalogPage({super.key, this.category, required this.onCategoryChanged});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  static const _defaultSorts = [
    Choice('terbaru', 'Terbaru'),
    Choice('harga_terendah', 'Harga terendah'),
    Choice('harga_tertinggi', 'Harga tertinggi'),
  ];

  final _search = TextEditingController();

  // ---- Filter yang sedang aktif (dikirim ke Django sebagai query string) ----
  String _category = '';
  final Set<String> _brands = {};
  final Set<String> _sizes = {};
  final Set<String> _conditions = {};
  String _minPrice = '';
  String _maxPrice = '';
  String _sort = 'terbaru';

  // ---- Data dari server ----
  List<Product> _products = [];
  CatalogOptions _options = const CatalogOptions();
  final Set<int> _wishlistIds = {};
  int _count = 0;
  int _page = 1;
  bool _hasNext = false;

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  /// Nomor request terakhir. Respons dari request lama (filter sudah diganti) diabaikan.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _category = _normalizeCategory(widget.category);
    _load();
  }

  @override
  void didUpdateWidget(covariant CatalogPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _normalizeCategory(widget.category);
    if (oldWidget.category != widget.category && next != _category) {
      _category = next;
      // Muat ulang setelah frame ini selesai dibangun.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Beranda mengirim label ("Atasan"), sedangkan Django butuh value ("atasan").
  String _normalizeCategory(String? value) => (value ?? '').trim().toLowerCase();

  void _snack(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  bool get _hasActiveFilters =>
      _search.text.trim().isNotEmpty ||
      _category.isNotEmpty ||
      _brands.isNotEmpty ||
      _sizes.isNotEmpty ||
      _conditions.isNotEmpty ||
      _minPrice.isNotEmpty ||
      _maxPrice.isNotEmpty ||
      _sort != 'terbaru';

  /// Jumlah filter di bottom sheet (untuk badge di tombol Filter).
  int get _sheetFilterCount =>
      _brands.length +
      _sizes.length +
      _conditions.length +
      (_minPrice.isEmpty ? 0 : 1) +
      (_maxPrice.isEmpty ? 0 : 1) +
      (_sort == 'terbaru' ? 0 : 1);

  /// Query string untuk Django. brand/size/condition boleh berulang (?brand=A&brand=B).
  Map<String, dynamic> _queryParams(int page) => {
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
        if (_category.isNotEmpty) 'category': _category,
        if (_brands.isNotEmpty) 'brand': _brands.toList(),
        if (_sizes.isNotEmpty) 'size': _sizes.toList(),
        if (_conditions.isNotEmpty) 'condition': _conditions.toList(),
        if (_minPrice.isNotEmpty) 'min_price': _minPrice,
        if (_maxPrice.isNotEmpty) 'max_price': _maxPrice,
        'sort': _sort,
        'page': '$page',
      };

  /// [more] = true untuk tombol "Muat lebih banyak" (halaman berikutnya ditambahkan ke grid).
  Future<void> _load({bool more = false}) async {
    final request = context.read<CookieRequest>();
    final page = more ? _page + 1 : 1;
    final requestId = ++_requestId;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });

    final url = Uri.parse('$baseUrl/katalog/api/').replace(queryParameters: _queryParams(page));
    try {
      final res = await request.get(url.toString());
      if (!mounted || requestId != _requestId) return;
      if (isOk(res)) {
        final products = asMapList(res['products']).map(Product.fromJson).toList();
        setState(() {
          _products = more ? [..._products, ...products] : products;
          for (final p in products) {
            if (p.inWishlist) {
              _wishlistIds.add(p.id);
            } else {
              _wishlistIds.remove(p.id);
            }
          }
          _options = CatalogOptions.fromJson(asMap(res['options']));
          _count = asInt(res['count']);
          _page = asInt(res['page'], page);
          _hasNext = res['has_next'] == true;
        });
      } else if (more) {
        _snack(apiMessage(res, 'Produk berikutnya gagal dimuat.'));
      } else {
        setState(() => _error = apiMessage(res, 'Katalog gagal dimuat.'));
      }
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      if (more) {
        _snack('Tidak bisa terhubung ke server.');
      } else {
        setState(() => _error = 'Gagal memuat katalog. Pastikan server Django hidup.');
      }
    }
    if (mounted && requestId == _requestId) {
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  /// Setelah kembali dari detail produk, status wishlist bisa berubah.
  /// Ambil ulang daftar id produk di wishlist supaya ikon hati di grid sesuai.
  Future<void> _syncWishlist() async {
    final request = context.read<CookieRequest>();
    if (!request.loggedIn) return;
    try {
      final res = await request.get('$baseUrl/wishlist/api/');
      if (!mounted || !isOk(res)) return;
      final ids = asMapList(res['items']).map((item) => asInt(asMap(item['product'])['id'])).toSet();
      setState(() {
        _wishlistIds
          ..clear()
          ..addAll(ids);
      });
    } catch (_) {
      // Tidak fatal: ikon hati akan benar lagi saat katalog dimuat ulang.
    }
  }

  Future<void> _openDetail(Product product) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProductDetailPage(productId: product.id)),
    );
    if (!mounted) return;
    if (deleted == true) {
      _load();
    } else {
      _syncWishlist();
    }
  }

  void _selectCategory(String value) {
    setState(() => _category = value);
    widget.onCategoryChanged(value.isEmpty ? null : value);
    _load();
  }

  void _resetFilters() {
    _search.clear();
    setState(() {
      _category = '';
      _brands.clear();
      _sizes.clear();
      _conditions.clear();
      _minPrice = '';
      _maxPrice = '';
      _sort = 'terbaru';
    });
    widget.onCategoryChanged(null);
    _load();
  }

  // ---------------- Bottom sheet filter ----------------

  Future<void> _openFilters() async {
    // Salinan sementara: baru dipakai kalau user menekan "Terapkan".
    final brands = {..._brands};
    final sizes = {..._sizes};
    final conditions = {..._conditions};
    final minPrice = TextEditingController(text: _minPrice);
    final maxPrice = TextEditingController(text: _maxPrice);
    var sort = _sort;
    final sorts = _options.sorts.isEmpty ? _defaultSorts : _options.sorts;

    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget title(String text) => Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Text(text, style: Theme.of(ctx).textTheme.labelLarge),
              );

          Widget toggleChips(List<Choice> choices, Set<String> selected) => Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final c in choices)
                    FilterChip(
                      label: Text(c.label),
                      selected: selected.contains(c.value),
                      onSelected: (on) => setSheet(() {
                        if (on) {
                          selected.add(c.value);
                        } else {
                          selected.remove(c.value);
                        }
                      }),
                    ),
                ],
              );

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Filter katalog', style: Theme.of(ctx).textTheme.headlineMedium),
                    title('Urutkan'),
                    Wrap(spacing: 8, children: [
                      for (final s in sorts)
                        ChoiceChip(
                          label: Text(s.label),
                          selected: sort == s.value,
                          onSelected: (_) => setSheet(() => sort = s.value),
                        ),
                    ]),
                    if (_options.brands.isNotEmpty) ...[
                      title('Brand'),
                      toggleChips([for (final b in _options.brands) Choice(b, b)], brands),
                    ],
                    if (_options.sizes.isNotEmpty) ...[
                      title('Size'),
                      toggleChips([for (final s in _options.sizes) Choice(s, s)], sizes),
                    ],
                    if (_options.conditions.isNotEmpty) ...[
                      title('Kondisi'),
                      toggleChips(_options.conditions, conditions),
                    ],
                    title('Rentang harga (Rp)'),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: minPrice,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(hintText: 'Minimum'),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('–'),
                      ),
                      Expanded(
                        child: TextField(
                          controller: maxPrice,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(hintText: 'Maksimum'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setSheet(() {
                            brands.clear();
                            sizes.clear();
                            conditions.clear();
                            minPrice.clear();
                            maxPrice.clear();
                            sort = 'terbaru';
                          }),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    // Controller sengaja tidak di-dispose: sheet masih beranimasi saat ditutup.
    if (apply != true || !mounted) return;

    var min = minPrice.text.trim();
    var max = maxPrice.text.trim();
    final minValue = int.tryParse(min);
    final maxValue = int.tryParse(max);
    if (minValue != null && maxValue != null && minValue > maxValue) {
      // Kalau terbalik, tukar supaya rentangnya tetap masuk akal.
      final temp = min;
      min = max;
      max = temp;
    }

    setState(() {
      _brands
        ..clear()
        ..addAll(brands);
      _sizes
        ..clear()
        ..addAll(sizes);
      _conditions
        ..clear()
        ..addAll(conditions);
      _minPrice = min;
      _maxPrice = max;
      _sort = sort;
    });
    _load();
  }

  // ---------------- Tampilan ----------------

  String _labelOf(List<Choice> choices, String value) =>
      choices.firstWhere((c) => c.value == value, orElse: () => Choice(value, value)).label;

  /// Chip filter aktif yang bisa dihapus satu per satu (seperti di versi web).
  List<Widget> _activeChips() {
    Widget chip(String label, VoidCallback onDeleted) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InputChip(label: Text(label), onDeleted: onDeleted),
        );
    void update(VoidCallback change) {
      setState(change);
      _load();
    }

    return [
      if (_search.text.trim().isNotEmpty)
        chip('"${_search.text.trim()}"', () {
          _search.clear();
          update(() {});
        }),
      for (final b in _brands) chip(b, () => update(() => _brands.remove(b))),
      for (final s in _sizes) chip('Size $s', () => update(() => _sizes.remove(s))),
      for (final c in _conditions)
        chip(_labelOf(_options.conditions, c), () => update(() => _conditions.remove(c))),
      if (_minPrice.isNotEmpty) chip('Min Rp$_minPrice', () => update(() => _minPrice = '')),
      if (_maxPrice.isNotEmpty) chip('Maks Rp$_maxPrice', () => update(() => _maxPrice = '')),
      if (_sort != 'terbaru')
        chip(_labelOf(_options.sorts.isEmpty ? _defaultSorts : _options.sorts, _sort),
            () => update(() => _sort = 'terbaru')),
    ];
  }

  Widget _searchBar() {
    final filterCount = _sheetFilterCount;
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Cari nama atau merek',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _search.clear();
                      _load();
                    },
                  ),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _load(),
        ),
      ),
      const SizedBox(width: 8),
      Badge(
        isLabelVisible: filterCount > 0,
        label: Text('$filterCount'),
        child: IconButton.outlined(
          tooltip: 'Filter',
          onPressed: _openFilters,
          icon: const Icon(Icons.tune),
        ),
      ),
    ]);
  }

  Widget _categoryChips() {
    final categories = [const Choice('', 'Semua'), ..._options.categories];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final c in categories)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(c.label),
              selected: _category == c.value,
              onSelected: (_) => _selectCategory(c.value),
            ),
          ),
      ]),
    );
  }

  Widget _grid() {
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 800
          ? 4
          : constraints.maxWidth >= 560
              ? 3
              : 2;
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
        itemBuilder: (context, i) {
          final product = _products[i];
          return ProductCard(
            product: product,
            onTap: () => _openDetail(product),
            action: product.isOwner
                ? null
                : WishlistButton(
                    productId: product.id,
                    initial: _wishlistIds.contains(product.id),
                    onChanged: (saved) => setState(() {
                      if (saved) {
                        _wishlistIds.add(product.id);
                      } else {
                        _wishlistIds.remove(product.id);
                      }
                    }),
                  ),
          );
        },
      );
    });
  }

  Widget _results() {
    if (_loading && _products.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(children: [
          Text(_error!, textAlign: TextAlign.center),
          TextButton(onPressed: _load, child: const Text('Coba lagi')),
        ]),
      );
    }
    if (_products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(children: [
          const Text(
            'Produk tidak ditemukan. Coba kata kunci atau filter lain.',
            textAlign: TextAlign.center,
          ),
          if (_hasActiveFilters)
            TextButton(onPressed: _resetFilters, child: const Text('Reset semua filter')),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_loading) const LinearProgressIndicator(),
      _grid(),
      if (_hasNext) ...[
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _loadingMore ? null : () => _load(more: true),
          child: Text(_loadingMore ? 'Memuat...' : 'Muat lebih banyak'),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final chips = _activeChips();
    return Scaffold(
      appBar: AppBar(title: const Text('Katalog'), backgroundColor: Colors.transparent),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _searchBar(),
                const SizedBox(height: 12),
                _categoryChips(),
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      ...chips,
                      TextButton(onPressed: _resetFilters, child: const Text('Hapus semua')),
                    ]),
                  ),
                ],
                const SizedBox(height: 12),
                if (!_loading || _products.isNotEmpty)
                  Text('$_count produk', style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 8),
                _results(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
