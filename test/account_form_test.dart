import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakaian_app/screens/login.dart';
import 'package:lapakaian_app/screens/register.dart';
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

  testWidgets('login menampilkan validasi untuk field kosong', (tester) async {
    await tester.pumpWidget(app(const LoginPage()));
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Nama pengguna wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('login dapat membuka halaman daftar', (tester) async {
    await tester.pumpWidget(app(const LoginPage()));
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Ulangi password'), findsOneWidget);
  });

  testWidgets('registrasi menolak password kurang dari 8 karakter',
      (tester) async {
    await tester.pumpWidget(app(const RegisterPage()));
    await tester.enterText(find.byType(TextFormField).at(0), 'naurah');
    await tester.enterText(find.byType(TextFormField).at(1), '1234567');
    await tester.enterText(find.byType(TextFormField).at(2), '1234567');
    await tester.tap(find.widgetWithText(FilledButton, 'Buat akun'));
    await tester.pumpAndSettle();

    expect(find.text('Password minimal 8 karakter.'), findsOneWidget);
  });

  testWidgets('registrasi menolak konfirmasi password yang berbeda',
      (tester) async {
    await tester.pumpWidget(app(const RegisterPage()));
    await tester.enterText(find.byType(TextFormField).at(0), 'naurah');
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.enterText(find.byType(TextFormField).at(2), 'password456');
    await tester.tap(find.widgetWithText(FilledButton, 'Buat akun'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi password belum sama.'), findsOneWidget);
  });
}
