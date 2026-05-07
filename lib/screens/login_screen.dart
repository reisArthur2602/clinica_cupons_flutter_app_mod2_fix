import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../api.dart';
import '../auth_store.dart';
import '../push_service.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _cpf = TextEditingController();
  final _senha = TextEditingController();
  bool _loading = false;
  String? _err;

  final LocalAuthentication _localAuth = LocalAuthentication();

  @override
  void dispose() {
    _cpf.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _maybeAskBiometric() async {
    // já ativou ou já perguntou? então não faz nada
    final enabled = await AuthStore.getBiometricEnabled();
    final asked = await AuthStore.getBiometricAsked();
    if (enabled || asked) return;

    if (!mounted) return;

    final choose = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Ativar biometria?'),
        content: const Text(
          'Você quer usar digital/rosto para entrar mais rápido nas próximas vezes?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Agora não'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ativar'),
          ),
        ],
      ),
    );

    // marca que já perguntou, pra não repetir
    await AuthStore.setBiometricAsked(true);

    if (choose != true) {
      await AuthStore.setBiometricEnabled(false);
      return;
    }

    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();

      if (!canCheck || !isSupported) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometria não disponível nesse aparelho.')),
        );
        await AuthStore.setBiometricEnabled(false);
        return;
      }

      // opcional: já testa uma autenticação
      final ok = await _localAuth.authenticate(
        localizedReason: 'Confirme para ativar a biometria',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      await AuthStore.setBiometricEnabled(ok);

      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometria ativada!')),
        );
      }
    } catch (_) {
      await AuthStore.setBiometricEnabled(false);
    }
  }

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _err = null;
    });

    final res = await Api.postJson('/login', {
      'cpf': _cpf.text.trim(),
      'senha': _senha.text,
    });

    if (!mounted) return;

    if (res['ok'] == true) {
      final token = (res['data']?['token'] ?? res['token'])?.toString();
      if (token == null || token.isEmpty) {
        setState(() {
          _loading = false;
          _err = 'Login OK, mas não veio token.';
        });
        return;
      }

      await AuthStore.saveToken(token);

      // ✅ Push: resolve o “primeira vez não registra”
      await PushService.syncTokenWithRetry(authToken: token);
      PushService.listenTokenRefresh(authToken: token);

      // ✅ pergunta biometria só no primeiro login
      await _maybeAskBiometric();

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomeScreen(token: token)),
      );
      return;
    }

    setState(() {
      _loading = false;
      _err = (res['error'] ?? 'Falha no login').toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Entrar')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _cpf,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'CPF',
                hintText: 'Somente números',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _senha,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Senha'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _login,
                child: _loading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Entrar'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _loading
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const RegisterScreen()),
                        ),
                child: const Text('Criar conta'),
              ),
            ),
            if (_err != null) ...[
              const SizedBox(height: 12),
              Text(_err!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
