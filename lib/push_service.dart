import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'api.dart';

class PushService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  static String? _lastSentToken;
  static StreamSubscription<String>? _refreshSub;
  static bool _listening = false;

  /// Faz retry com backoff (2s, 3s, 5s, 8s...) e um timeout total maior,
  /// porque em release recém-instalado o token pode demorar bastante.
  static Future<void> syncTokenWithRetry({
    required String authToken,
    String platform = 'android',
    int attempts = 15, // ✅ mais tentativas (primeiro boot pode demorar)
    Duration initialDelay = const Duration(seconds: 2),
  }) async {
    // Permissão (Android 13+)
    try {
      await _fcm.requestPermission(alert: true, badge: true, sound: true);
    } catch (_) {}

    String? fcmToken;

    Duration delay = initialDelay;
    for (int i = 1; i <= attempts; i++) {
      try {
        fcmToken = await _fcm.getToken();
      } catch (e) {
        fcmToken = null;
      }

      if (fcmToken != null && fcmToken.isNotEmpty) {
        // debug
        // ignore: avoid_print
        print('✅ FCM TOKEN obtido (tentativa $i): $fcmToken');
        break;
      }

      // debug
      // ignore: avoid_print
      print('⏳ FCM token ainda null/vazio (tentativa $i/$attempts). Aguardando ${delay.inSeconds}s...');

      await Future.delayed(delay);

      // backoff leve (máx 12s)
      final next = (delay.inMilliseconds * 1.6).round();
      delay = Duration(milliseconds: next > 12000 ? 12000 : next);
    }

    if (fcmToken == null || fcmToken.isEmpty) {
      // ignore: avoid_print
      print('❌ Não consegui obter FCM token após $attempts tentativas.');
      return;
    }

    // Evita reenviar repetido
    if (_lastSentToken == fcmToken) {
      // ignore: avoid_print
      print('ℹ️ Token igual ao último enviado. Não reenviando.');
      return;
    }

    // Envia pro backend
    final res = await Api.postJson(
      '/me/push-token',
      {'token': fcmToken, 'platform': platform},
      token: authToken,
    );

    if (res['ok'] == true) {
      _lastSentToken = fcmToken;
      // ignore: avoid_print
      print('✅ Token salvo no servidor.');
    } else {
      _lastSentToken = null;
      // ignore: avoid_print
      print('❌ Falha ao salvar token no servidor: ${res['error'] ?? res}');
    }
  }

  /// Escuta refresh do token e re-salva no backend.
  /// ✅ Agora ele SEMPRE substitui o listener quando um novo usuário logar,
  /// evitando ficar preso ao authToken antigo.
  static void listenTokenRefresh({
    required String authToken,
    String platform = 'android',
  }) {
    _refreshSub?.cancel(); // ✅ troca o listener em cada login
    _listening = true;

    _refreshSub = _fcm.onTokenRefresh.listen((newToken) async {
      if (newToken.isEmpty) return;

      if (_lastSentToken == newToken) return;

      // ignore: avoid_print
      print('🔄 FCM token refresh: $newToken');

      final res = await Api.postJson(
        '/me/push-token',
        {'token': newToken, 'platform': platform},
        token: authToken,
      );

      if (res['ok'] == true) {
        _lastSentToken = newToken;
        // ignore: avoid_print
        print('✅ Token refresh salvo no servidor.');
      } else {
        _lastSentToken = null;
        // ignore: avoid_print
        print('❌ Falha ao salvar token refresh: ${res['error'] ?? res}');
      }
    });
  }

  static Future<void> dispose() async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    _listening = false;
  }
}
