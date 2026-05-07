import 'dart:async'; // <<< necessário para TimeoutException
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class Api {
  static const String baseUrl =
      'https://cupons.centroclinicomaster.com.br/back/api';

  static Uri _u(String path, {Map<String, String>? query}) {
    // garante que path comece com "/"
    final p = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$p').replace(queryParameters: query);
  }

  static Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final uri = _u(path, query: token != null ? {'token': token} : null);

    try {
      final resp = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      return _decode(resp);
    } on TimeoutException {
      return {
        'ok': false,
        'error': 'Tempo esgotado (timeout) conectando na API.',
      };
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

  static Future<Map<String, dynamic>> getJson(
    String path, {
    required String token,
  }) async {
    final uri = _u(path, query: {'token': token});

    try {
      final resp = await http
          .get(
            uri,
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 20));

      return _decode(resp);
    } on TimeoutException {
      return {
        'ok': false,
        'error': 'Tempo esgotado (timeout) conectando na API.',
      };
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

  static Map<String, dynamic> _decode(http.Response resp) {
    final contentType = (resp.headers['content-type'] ?? '').toLowerCase();
    final text = resp.body;

    // se veio HTML (host/proxy), ou qualquer coisa que não seja JSON:
    if (!contentType.contains('application/json')) {
      final snippet = text.substring(0, text.length > 400 ? 400 : text.length);
      return {
        'ok': false,
        'error': 'Resposta não-JSON do servidor',
        'details': {
          'status': resp.statusCode,
          'contentType': contentType,
          'body': snippet,
        }
      };
    }

    try {
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic>
          ? decoded
          : {
              'ok': false,
              'error': 'JSON inválido (não é objeto)',
              'details': {'status': resp.statusCode}
            };
    } catch (e) {
      return {
        'ok': false,
        'error': 'Falha ao decodificar JSON',
        'details': {'status': resp.statusCode, 'message': e.toString()}
      };
    }
  }
}
