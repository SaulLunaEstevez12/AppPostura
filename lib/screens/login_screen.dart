import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/locator.dart';
import '/core/api/api_service.dart';
import '/core/session_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userCtrl = TextEditingController(text: 'saul');   // demo
  final _passCtrl = TextEditingController(text: '1234');   // demo
  bool _loading = false;

  Future<void> _doLogin() async {
    setState(() => _loading = true);
    try {
      final api = locator<ApiService>();
      final res = await api.authSimpleGet(_userCtrl.text.trim(), _passCtrl.text);

      // guarda sesión global (dispara refreshListenable del router)
      locator<SessionState>().signIn(id: res.userId, name: res.displayName);

      if (!context.mounted) return;
      context.go('/dashboard'); // entra al shell; redirect ya no te bloquea
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Iniciar sesión')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _userCtrl, decoration: const InputDecoration(labelText: 'Usuario o correo')),
            const SizedBox(height: 12),
            TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Contraseña')),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _doLogin,
                icon: const Icon(Icons.login),
                label: Text(_loading ? 'Entrando...' : 'Entrar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
