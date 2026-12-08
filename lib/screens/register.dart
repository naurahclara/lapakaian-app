import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../widgets.dart';
import 'login.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  String _firstError(Map res) {
    final errors = res['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) {
        return first.first['message'].toString();
      }
    }
    return res['message']?.toString() ?? 'Registrasi gagal.';
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    final request = context.read<CookieRequest>();
    setState(() => _loading = true);
    try {
      final user = _username.text.trim();
      final res = await request.post('$baseUrl/akun/api/register/', {
        'username': user,
        'password1': _password.text,
        'password2': _confirm.text,
      });
      if (!mounted) return;
      if (res['status'] == true) {
        dynamic loginResult;
        try {
          loginResult = await request.login('$baseUrl/akun/api/login/', {
            'username': user,
            'password': _password.text,
          });
        } catch (_) {
          loginResult = null;
        }
        if (!mounted) return;
        if (!request.loggedIn) {
          final message = loginResult is Map
              ? loginResult['message']?.toString()
              : null;
          _snack(
            message ??
                'Akun berhasil dibuat, tetapi login otomatis gagal. Silakan masuk.',
          );
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          );
          return;
        }
        Navigator.of(context).pop(true);
        _snack('Akun berhasil dibuat. Selamat datang di LaPAKAIAN!');
      } else {
        _snack(_firstError(res));
      }
    } catch (_) {
      if (mounted) _snack('Tidak bisa terhubung ke server.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Logo(), backgroundColor: Colors.transparent),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Daftar', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _username,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama pengguna',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nama pengguna wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Password'),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Password wajib diisi.';
                      }
                      if (value.length < 8) {
                        return 'Password minimal 8 karakter.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Ulangi password',
                    ),
                    validator: (value) => value != _password.text
                        ? 'Konfirmasi password belum sama.'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: Text(_loading ? 'Memproses...' : 'Buat akun'),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                ),
                child: const Text('Sudah punya akun? Masuk'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
