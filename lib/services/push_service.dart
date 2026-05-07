import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';

class PushService {
  /// 1) pede permissão (Android 13+ / iOS)
  static Future<void> requestPermission() async {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  /// Aqui você vai chamar sua API pra salvar o token
  static Future<void> saveTokenToApi({
    required String cpf,
    required String token,
  }) async {
    // TODO: troque pelo seu request real
    // Exemplo (pseudo):
    // await http.post(
    //   Uri.parse('https://.../push/register'),
    //   headers: {'Content-Type': 'application/json'},
    //   body: jsonEncode({'cpf': cpf, 'token': token}),
    // );

    print("📲 Enviando token pra API | cpf=$cpf token=$token");
  }

  /// 2) tenta pegar token com retry (resolve “só na 2ª vez”)
  static Future<void> syncTokenWithRetry(String cpf) async {
    await requestPermission();

    String? token;
    for (var i = 0; i < 6; i++) {
      token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) break;
      await Future.delayed(const Duration(seconds: 2));
    }

    if (token == null || token.isEmpty) {
      print("⚠️ FCM token ainda não disponível.");
      return;
    }

    print("✅ FCM TOKEN => $token");
    await saveTokenToApi(cpf: cpf, token: token);
  }

  /// 3) escuta troca de token e re-salva automaticamente
  static StreamSubscription<String> listenTokenRefresh(String cpf) {
    return FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      print("🔁 Token refresh => $newToken");
      await saveTokenToApi(cpf: cpf, token: newToken);
    });
  }
}
