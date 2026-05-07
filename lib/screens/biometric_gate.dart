import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

/// Gate simples: se biometria estiver habilitada nas configurações do app,
/// esta tela força desbloqueio (digital/face/pin do sistema) antes de abrir o app.
class BiometricGate extends StatefulWidget {
  final Widget child;
  const BiometricGate({super.key, required this.child});

  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate> {
  final _auth = LocalAuthentication();

  bool _unlocked = false;
  bool _loading = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    // tenta automaticamente ao abrir
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryUnlock());
  }

  Future<void> _tryUnlock() async {
    if (_unlocked || _loading) return;
    setState(() {
      _loading = true;
      _err = null;
    });

    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      if (!canCheck && !isSupported) {
        setState(() {
          _loading = false;
          _err = 'Este aparelho não suporta biometria.';
        });
        return;
      }

      final ok = await _auth.authenticate(
        localizedReason: 'Desbloqueie para acessar seus cupons',
        options: const AuthenticationOptions(
          biometricOnly: false, // permite PIN/padrão do sistema como fallback
          stickyAuth: true,
        ),
      );

      if (!mounted) return;

      setState(() {
        _unlocked = ok;
        _loading = false;
        _err = ok ? null : 'Não foi possível desbloquear.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _err = 'Erro ao usar biometria: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;

    return Scaffold(
      appBar: AppBar(title: const Text('Desbloquear')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.fingerprint, size: 64),
              const SizedBox(height: 12),
              const Text('Use sua impressão digital para entrar.'),
              if (_err != null) ...[
                const SizedBox(height: 12),
                Text(_err!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _tryUnlock,
                  child: _loading
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Desbloquear'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
