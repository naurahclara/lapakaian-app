import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakaian_app/models/product.dart';
import 'package:lapakaian_app/screens/product_form.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget app(Widget home) {
    return Provider<CookieRequest>(
      create: (_) => CookieRequest(),
      child: MaterialApp(home: home),
    );
  }

  testWidgets('tambah listing menolak form kosong', (tester) async {
    await tester.pumpWidget(app(const ProductFormPage()));
    final submitButton = find.widgetWithText(FilledButton, 'Tambah listing');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Nama produk wajib diisi.'), findsOneWidget);
    expect(find.text('Deskripsi wajib diisi.'), findsOneWidget);
    expect(find.text('Pilih kategori.'), findsOneWidget);
    expect(find.text('Size wajib diisi.'), findsOneWidget);
    expect(find.text('Pilih kondisi.'), findsOneWidget);
    expect(find.text('Harga produk harus lebih besar dari 0.'), findsOneWidget);
  });

  testWidgets('harga nol atau negatif ditolak di sisi klien', (tester) async {
    await tester.pumpWidget(app(const ProductFormPage()));
    await tester.enterText(find.byType(TextFormField).at(0), 'Kemeja flanel');
    await tester.enterText(find.byType(TextFormField).at(2), 'Deskripsi singkat');
    await tester.enterText(find.byType(TextFormField).at(3), 'M');
    await tester.enterText(find.byType(TextFormField).at(4), '0');
    final submitButton = find.widgetWithText(FilledButton, 'Tambah listing');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Harga produk harus lebih besar dari 0.'), findsOneWidget);
  });

  testWidgets('mode edit menampilkan data awal dan judul yang sesuai',
      (tester) async {
    const product = Product(
      id: 1,
      name: 'Kemeja flanel',
      brand: 'Lokal',
      size: 'M',
      priceDisplay: 'Rp50.000',
      price: 50000,
      description: 'Deskripsi singkat',
      category: 'atasan',
      condition: 'good',
    );
    await tester.pumpWidget(app(const ProductFormPage(product: product)));

    expect(find.text('Edit Listing'), findsOneWidget);
    expect(find.text('Simpan perubahan'), findsOneWidget);
    expect(find.text('Kemeja flanel'), findsOneWidget);
    expect(find.text('50000'), findsOneWidget);
  });
}
