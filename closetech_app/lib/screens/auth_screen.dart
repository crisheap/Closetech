import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hide = true;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final app = context.read<AppState>();
    final err = _register
        ? await app.register(_email.text, _pass.text, _name.text)
        : await app.login(_email.text, _pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) snack(context, err);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Form(
              key: _form,
              child: Column(children: [
                const Text('CLOSETECH', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 3)),
                const SizedBox(height: 6),
                const Text('Tu clóset digital con IA', style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 36),
                if (_register) ...[
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(hintText: 'Nombre'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa tu nombre' : null,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(hintText: 'Correo electrónico'),
                  validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Correo no válido' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pass,
                  obscureText: _hide,
                  decoration: InputDecoration(
                    hintText: 'Contraseña',
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_register ? 'Crear cuenta' : 'Iniciar sesión'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => _register = !_register),
                  child: Text(_register ? '¿Ya tienes cuenta? Inicia sesión' : '¿No tienes cuenta? Regístrate',
                      style: const TextStyle(color: Colors.black87)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
