import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../auth_store.dart';
import '../models.dart';
import 'coupon_details_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  final String token;
  const HomeScreen({super.key, required this.token});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  bool _loading = true;
  String? _err;

  List<CouponItem> _items = [];
  bool _activating = false;

  // filtros
  String _filter = 'TODOS';
  bool _showExpired = false;

  // auto refresh
  Timer? _autoTimer;
  bool _fetching = false;

  static const _kShowExpired = 'show_expired_coupons';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  Future<void> _boot() async {
    await _loadPrefs();
    await _load();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoTimer?.cancel();
    _autoTimer = null;
    super.dispose();
  }

  // quando volta pro app, atualiza
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
    }
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getBool(_kShowExpired) ?? false;
    if (!mounted) return;
    setState(() => _showExpired = v);

    // se expirados estiver OFF e filtro estava EXPIRADOS, volta pra TODOS
    if (!_showExpired && _filter == 'EXPIRADOS') {
      setState(() => _filter = 'TODOS');
    }
  }

  Future<void> _saveShowExpired(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kShowExpired, v);
  }

  void _startAutoRefresh() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (_fetching) return;
    _fetching = true;

    if (!mounted) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _err = null;
      });
    } else {
      // silent: só limpa erro, sem spinner geral
      setState(() => _err = null);
    }

    final res = await Api.getJson('/coupons', token: widget.token);

    if (!mounted) {
      _fetching = false;
      return;
    }

    if (res['ok'] == true) {
      final data = res['data'] ?? res;
      final list = (data['coupons'] as List?) ?? const [];

      final parsed = list
          .map((e) => CouponItem.fromJson(Map<String, dynamic>.from(e as Map)))
          // regra: CANCELADO nunca aparece
          .where((c) => c.statusShow != 'CANCELADO' && c.status != 'CANCELADO')
          .toList();

      setState(() {
        _items = parsed;
        _loading = false;
      });
    } else {
      // se silent, não “estoura” a tela com erro, mas você ainda pode ver se quiser
      setState(() {
        _loading = false;
        _err = (res['error'] ?? 'Erro ao carregar cupons').toString();
      });
    }

    _fetching = false;
  }

  /// ✅ Sair (trocar conta) = APAGA token e volta pro login
  Future<void> _logoutAndGoToLogin() async {
    await AuthStore.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  /// ✅ Fechar app = NÃO apaga token
  void _closeApp() {
    SystemNavigator.pop();
  }

  Future<void> _activateFromList(CouponItem c) async {
    if (_activating) return;
    setState(() => _activating = true);

    final res = await Api.postJson(
      '/coupons/activate',
      {'user_coupon_id': c.userCouponId},
      token: widget.token,
    );

    if (!mounted) return;
    setState(() => _activating = false);

    if (res['ok'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cupom ativado!')),
      );
      _load(silent: true);
    } else {
      final msg = (res['error'] ?? 'Não foi possível ativar.').toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  String _fmtDateBr(String iso) {
    try {
      final d = DateTime.parse(iso);
      return DateFormat('dd/MM/yyyy').format(d);
    } catch (_) {
      return iso;
    }
  }

  Color _statusColor(BuildContext context, String s) {
    final cs = Theme.of(context).colorScheme;
    switch (s) {
      case 'ATIVO':
        return cs.primary;
      case 'DESATIVADO':
        return cs.tertiary;
      case 'USADO':
        return cs.secondary;
      case 'EXPIRADO':
        return cs.error;
      case 'CANCELADO':
        return cs.outline;
      default:
        return cs.outline;
    }
  }

  List<CouponItem> get _visibleItems {
    // se "mostrar expirados" estiver desligado, filtramos fora
    if (_showExpired) return _items;
    return _items.where((c) => c.statusShow != 'EXPIRADO').toList();
  }

  List<CouponItem> get _filteredItems {
    final base = _visibleItems;
    final f = _filter;

    if (f == 'TODOS') return base;

    return base.where((c) {
      final s = c.statusShow;
      switch (f) {
        case 'DISPONIVEIS':
          return s == 'DESATIVADO';
        case 'ATIVOS':
          return s == 'ATIVO';
        case 'USADOS':
          return s == 'USADO';
        case 'EXPIRADOS':
          return s == 'EXPIRADO';
        default:
          return true;
      }
    }).toList();
  }

  Widget _statusChip(BuildContext context, String s) {
    final c = _statusColor(context, s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        border: Border.all(color: c.withOpacity(0.35)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        s,
        style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }

  List<ButtonSegment<String>> get _segments {
    final segs = <ButtonSegment<String>>[
      const ButtonSegment(value: 'TODOS', label: Text('Todos')),
      const ButtonSegment(value: 'DISPONIVEIS', label: Text('Disponíveis')),
      const ButtonSegment(value: 'ATIVOS', label: Text('Ativos')),
      const ButtonSegment(value: 'USADOS', label: Text('Usados')),
    ];

    // Só mostra “Expirados” se o toggle estiver ligado
    if (_showExpired) {
      segs.add(const ButtonSegment(value: 'EXPIRADOS', label: Text('Expirados')));
    }

    return segs;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).viewPadding.bottom;

    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _err != null && _items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_err!),
                ),
              )
            : Column(
                children: [
                  // ✅ toggle de expirados
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Mostrar cupons expirados',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Switch(
                          value: _showExpired,
                          onChanged: (v) async {
                            setState(() => _showExpired = v);
                            await _saveShowExpired(v);

                            // se desligar e estava no filtro “EXPIRADOS”, volta pra “TODOS”
                            if (!v && _filter == 'EXPIRADOS') {
                              setState(() => _filter = 'TODOS');
                            }
                          },
                        )
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<String>(
                        segments: _segments,
                        selected: {_filter},
                        onSelectionChanged: (s) {
                          setState(() => _filter = s.first);
                        },
                      ),
                    ),
                  ),

                  Expanded(
                    child: _filteredItems.isEmpty
                        ? const Center(child: Text('Nenhum cupom para este filtro.'))
                        : ListView.builder(
                            padding: EdgeInsets.fromLTRB(12, 8, 12, 16 + bottomPad),
                            itemCount: _filteredItems.length,
                            itemBuilder: (context, i) {
                              final c = _filteredItems[i];
                              final validUntilBr = _fmtDateBr(c.validUntil);
                              final canActivate = c.statusShow == 'DESATIVADO';
                              final isActive = c.statusShow == 'ATIVO';

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                elevation: 0.5,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () async {
                                    final changed = await Navigator.of(context).push<bool>(
                                      MaterialPageRoute(
                                        builder: (_) => CouponDetailsScreen(token: widget.token, item: c),
                                      ),
                                    );
                                    if (changed == true) _load(silent: true);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    c.titulo,
                                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    '${c.especialidade} • ${c.descontoLabel}',
                                                    style: TextStyle(color: Theme.of(context).hintColor),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            _statusChip(context, c.statusShow),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            Icon(Icons.event, size: 18, color: Theme.of(context).hintColor),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Válido até $validUntilBr',
                                              style: TextStyle(color: Theme.of(context).hintColor),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        if (isActive) ...[
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: Theme.of(context).dividerColor),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    c.code,
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w700,
                                                      letterSpacing: 0.6,
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip: 'Copiar código',
                                                  onPressed: () async {
                                                    await Clipboard.setData(ClipboardData(text: c.code));
                                                    if (!mounted) return;
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(content: Text('Código copiado!')),
                                                    );
                                                  },
                                                  icon: const Icon(Icons.copy),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                        ],
                                        Row(
                                          children: [
                                            if (canActivate)
                                              Expanded(
                                                child: FilledButton.icon(
                                                  onPressed: _activating ? null : () => _activateFromList(c),
                                                  icon: const Icon(Icons.play_circle_fill),
                                                  label: const Text('Ativar'),
                                                ),
                                              )
                                            else
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () async {
                                                    final changed = await Navigator.of(context).push<bool>(
                                                      MaterialPageRoute(
                                                        builder: (_) => CouponDetailsScreen(token: widget.token, item: c),
                                                      ),
                                                    );
                                                    if (changed == true) _load(silent: true);
                                                  },
                                                  icon: const Icon(Icons.visibility),
                                                  label: const Text('Ver detalhes'),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus cupons'),
        // ✅ sem botão manual de refresh
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'profile') {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ProfileScreen(token: widget.token)),
                );
                _load(silent: true);
              }
              if (v == 'close') {
                _closeApp();
              }
              if (v == 'logout') {
                _logoutAndGoToLogin();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Meus dados / Configurações')),
              PopupMenuItem(value: 'close', child: Text('Fechar app')),
              PopupMenuItem(value: 'logout', child: Text('Sair (trocar conta)')),
            ],
          ),
        ],
      ),
      body: body,
    );
  }
}
