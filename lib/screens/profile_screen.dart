import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:http/http.dart' as http;

import '../api.dart';
import '../auth_store.dart';

class ProfileScreen extends StatefulWidget {
  final String token;
  const ProfileScreen({super.key, required this.token});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _err;

  // dados
  final _cpfCtrl = TextEditingController();
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _telefone = TextEditingController();
  final _cidade = TextEditingController();
  String _sexo = 'M';

  bool _biometricEnabled = false;

  final _phoneMask = MaskTextInputFormatter(
    mask: '(##) #####-####',
    filter: {"#": RegExp(r'[0-9]')},
  );

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _cpfCtrl.dispose();
    _nome.dispose();
    _email.dispose();
    _telefone.dispose();
    _cidade.dispose();
    super.dispose();
  }

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

  Future<void> _init() async {
    final bio = await AuthStore.getBiometricEnabled();
    if (!mounted) return;
    setState(() => _biometricEnabled = bio);
    await _loadMe();
  }

  Future<void> _loadMe() async {
    setState(() {
      _loading = true;
      _err = null;
    });

    final res = await Api.getJson('/me', token: widget.token);
    if (!mounted) return;

    if (res['ok'] == true) {
      final data = res['data'] ?? res;
      final u = (data['user'] as Map?) ?? const {};

      setState(() {
        _nome.text = (u['nome'] ?? '').toString();
        _email.text = (u['email'] ?? '').toString();
        _telefone.text = (u['telefone'] ?? '').toString();
        _cidade.text = (u['cidade'] ?? '').toString();

        _cpfCtrl.text = (u['cpf'] ?? '').toString();

        final sx = (u['sexo'] ?? '').toString().trim();
        _sexo = (sx.isEmpty) ? 'M' : sx;

        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = false;
      _err = (res['error'] ?? 'Erro ao carregar perfil').toString();
    });
  }

  // ✅ PUT /me (compatível com sua API)
  Future<Map<String, dynamic>> _putJson(
    String path,
    Map<String, dynamic> body, {
    required String authToken,
  }) async {
    final p = path.startsWith('/') ? path : '/$path';

    final uri = Uri.parse('${Api.baseUrl}$p').replace(
      queryParameters: {'token': authToken},
    );

    try {
      final resp = await http
          .put(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      final contentType = (resp.headers['content-type'] ?? '').toLowerCase();
      final text = resp.body;

      if (!contentType.contains('application/json')) {
        final snippet = text.substring(0, text.length > 400 ? 400 : text.length);
        return {
          'ok': false,
          'error': 'Resposta não-JSON do servidor',
          'details': {
            'status': resp.statusCode,
            'contentType': contentType,
            'body': snippet,
          },
        };
      }

      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;

      return {
        'ok': false,
        'error': 'JSON inválido (não é objeto)',
        'details': {'status': resp.statusCode},
      };
    } on TimeoutException {
      return {'ok': false, 'error': 'Tempo esgotado (timeout) conectando na API.'};
    } on SocketException catch (e) {
      return {
        'ok': false,
        'error': 'Sem conexão / DNS / bloqueio de rede.',
        'details': {'message': e.message},
      };
    } catch (e) {
      return {
        'ok': false,
        'error': 'Falha ao chamar API (release).',
        'details': {'message': e.toString()},
      };
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _err = null;
    });

    final body = <String, dynamic>{
      'nome': _nome.text.trim(),
      'email': _email.text.trim(),
      'telefone': _onlyDigits(_telefone.text),
      'cidade': _cidade.text.trim(),
      'sexo': _sexo,
    };

    body.removeWhere((k, v) => v is String && v.trim().isEmpty);

    final res = await _putJson(
      '/me',
      body,
      authToken: widget.token,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (res['ok'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dados atualizados!')),
      );
      await _loadMe();
      return;
    }

    final msg = (res['error'] ?? 'Não foi possível salvar.').toString();
    setState(() => _err = msg);
  }

  Future<void> _toggleBiometric(bool v) async {
    await AuthStore.setBiometricEnabled(v);
    if (!mounted) return;

    setState(() => _biometricEnabled = v);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(v ? 'Biometria ativada.' : 'Biometria desativada.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus dados'),
        actions: [
          IconButton(
            tooltip: 'Recarregar',
            onPressed: _loading ? null : _loadMe,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_err!),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        title: const Text('Desbloquear com impressão digital'),
                        subtitle: const Text(
                          'Ao abrir o app, vai pedir biometria (ou PIN do celular).',
                        ),
                        value: _biometricEnabled,
                        onChanged: _toggleBiometric,
                      ),
                      const Divider(),

                      // 🔒 CPF DESABILITADO (cinza)
                      TextField(
                        controller: _cpfCtrl,
                        enabled: false,
                        decoration: const InputDecoration(labelText: 'CPF'),
                      ),
                      const SizedBox(height: 12),

                      // 🔒 NOME DESABILITADO (cinza)
                      TextField(
                        controller: _nome,
                        enabled: false,
                        decoration: const InputDecoration(labelText: 'Nome'),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: _email,
                        decoration: const InputDecoration(labelText: 'E-mail'),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: _telefone,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [_phoneMask],
                        decoration: const InputDecoration(labelText: 'Telefone'),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: _cidade,
                        decoration: const InputDecoration(labelText: 'Cidade'),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          const Text('Sexo:'),
                          const SizedBox(width: 12),
                          DropdownButton<String>(
                            value: _sexo,
                            items: const [
                              DropdownMenuItem(value: 'M', child: Text('M')),
                              DropdownMenuItem(value: 'F', child: Text('F')),
                              DropdownMenuItem(value: 'O', child: Text('O')),
                            ],
                            onChanged: (v) => setState(() => _sexo = v ?? 'M'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Salvar alterações'),
                      ),
                    ],
                  ),
                ),
    );
  }
}
