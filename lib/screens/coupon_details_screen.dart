import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../api.dart';
import '../models.dart';

class CouponDetailsScreen extends StatefulWidget {
  final String token;
  final CouponItem item;
  const CouponDetailsScreen({super.key, required this.token, required this.item});

  @override
  State<CouponDetailsScreen> createState() => _CouponDetailsScreenState();
}

class _CouponDetailsScreenState extends State<CouponDetailsScreen> {
  bool _loading = false;
  String? _msg;

  String _fmtDateBr(String iso) {
    try {
      final d = DateTime.parse(iso);
      return DateFormat('dd/MM/yyyy').format(d);
    } catch (_) {
      return iso;
    }
  }

  Future<void> _activate() async {
    setState(() {
      _loading = true;
      _msg = null;
    });

    final res = await Api.postJson(
      '/coupons/activate',
      {'user_coupon_id': widget.item.userCouponId},
      token: widget.token,
    );

    if (!mounted) return;

    if (res['ok'] == true) {
      setState(() {
        _loading = false;
        _msg = 'Cupom ativado!';
      });
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _loading = false;
      _msg = (res['error'] ?? 'Falhou').toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.item;

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do cupom')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.titulo, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(context, c.statusShow),
                _chip(context, c.especialidade.isEmpty ? '—' : c.especialidade),
                _chip(context, 'Desconto ${c.descontoLabel}'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.event, size: 18, color: Theme.of(context).hintColor),
                const SizedBox(width: 6),
                Text('Válido até ${_fmtDateBr(c.validUntil)}', style: TextStyle(color: Theme.of(context).hintColor)),
              ],
            ),
            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Código do cupom', style: TextStyle(color: Theme.of(context).hintColor)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            c.code,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copiar código',
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: c.code));
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Código copiado!')));
                          },
                          icon: const Icon(Icons.copy),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: QrImageView(
                        data: c.code,
                        size: 180,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Mostre este QR no balcão, se necessário.',
                        style: TextStyle(color: Theme.of(context).hintColor),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            if (_msg != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_msg!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),

            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_loading || c.statusShow != 'DESATIVADO') ? null : _activate,
                child: _loading
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Ativar cupom'),
              ),
            ),
            if (c.statusShow != 'DESATIVADO')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Só dá para ativar quando está DESATIVADO.', style: TextStyle(color: Colors.grey)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String text) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}
