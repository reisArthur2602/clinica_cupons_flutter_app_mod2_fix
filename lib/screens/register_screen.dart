import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import '../api.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nome = TextEditingController();
  final _cpf = TextEditingController();
  final _senha = TextEditingController();
  final _email = TextEditingController();
  final _telefone = TextEditingController();
  final _cidade = TextEditingController();
  final _dataNasc = TextEditingController(); // exibe dd/MM/yyyy
  String _sexo = 'M';

  final _cpfMask = MaskTextInputFormatter(mask: '###.###.###-##', filter: {"#": RegExp(r'[0-9]')});
  final _phoneMask = MaskTextInputFormatter(mask: '(##) #####-####', filter: {"#": RegExp(r'[0-9]')});
  DateTime? _birthDate;

  bool _loading = false;
  String? _msg;
  String? _err;

  @override
  void dispose() {
    _nome.dispose();
    _cpf.dispose();
    _senha.dispose();
    _email.dispose();
    _telefone.dispose();
    _cidade.dispose();
    _dataNasc.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    setState(() {
      _loading = true;
      _msg = null;
      _err = null;
    });

    final body = <String, dynamic>{
      'nome': _nome.text.trim(),
      // a API limpa, mas mandamos já normalizado
      'cpf': _onlyDigits(_cpf.text),
      'senha': _senha.text,
      'sexo': _sexo,
      // a API EXIGE YYYY-MM-DD
      'data_nascimento': _birthDate == null ? '' : DateFormat('yyyy-MM-dd').format(_birthDate!),
      'cidade': _cidade.text.trim(),
      'telefone': _onlyDigits(_telefone.text),
      'email': _email.text.trim(),
    };
    body.removeWhere((k, v) => v is String && v.trim().isEmpty);

    final res = await Api.postJson('/register', body);

    if (!mounted) return;

    if (res['ok'] == true) {
      setState(() {
        _loading = false;
        _msg = (res['data']?['message'] ?? res['message'] ?? 'Cadastro realizado!').toString();
      });

      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      Navigator.of(context).pop(); // volta para login
      return;
    }

    setState(() {
      _loading = false;
      _err = (res['error'] ?? 'Falha no cadastro').toString();
    });
  }

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'\D'), '');

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'BR'),
      initialDate: _birthDate ?? DateTime(now.year - 18, 1, 1),
      firstDate: DateTime(1900, 1, 1),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        _dataNasc.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastro')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _nome, decoration: const InputDecoration(labelText: 'Nome')),
            const SizedBox(height: 12),
            TextField(
              controller: _cpf,
              keyboardType: TextInputType.number,
              inputFormatters: [_cpfMask],
              decoration: const InputDecoration(labelText: 'CPF'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _senha,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Senha'),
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
            const SizedBox(height: 12),
            TextField(
              controller: _dataNasc,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Data de nascimento',
                hintText: 'dd/MM/aaaa',
                suffixIcon: Icon(Icons.calendar_today),
              ),
              onTap: _pickBirthDate,
            ),
            const SizedBox(height: 12),
            TextField(controller: _cidade, decoration: const InputDecoration(labelText: 'Cidade')),
            const SizedBox(height: 12),
            TextField(
              controller: _telefone,
              keyboardType: TextInputType.phone,
              inputFormatters: [_phoneMask],
              decoration: const InputDecoration(labelText: 'Telefone'),
            ),
            const SizedBox(height: 12),
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-mail')),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _register,
                child: _loading
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Cadastrar'),
              ),
            ),
            if (_msg != null) ...[
              const SizedBox(height: 12),
              Text(_msg!, style: const TextStyle(color: Colors.green)),
            ],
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
