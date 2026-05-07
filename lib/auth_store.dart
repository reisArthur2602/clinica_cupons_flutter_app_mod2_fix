import 'package:shared_preferences/shared_preferences.dart';

class AuthStore {
  static const _kToken = 'token';
  static const _kBiometricEnabled = 'biometric_enabled';
  static const _kBiometricAsked = 'biometric_asked';

  static Future<void> saveToken(String token) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kToken, token);
  }

  static Future<String?> getToken() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kToken);
  }

  static Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kBiometricEnabled, enabled);
  }

  static Future<bool> getBiometricEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kBiometricEnabled) ?? false;
  }

  static Future<void> setBiometricAsked(bool asked) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kBiometricAsked, asked);
  }

  static Future<bool> getBiometricAsked() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kBiometricAsked) ?? false;
  }
}
