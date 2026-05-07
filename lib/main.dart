import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:firebase_core/firebase_core.dart';

import 'auth_store.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/biometric_gate.dart';
import 'push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cupons da Clínica',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('pt', 'BR'),
        Locale('en', 'US'),
      ],
      home: const Bootstrap(),
    );
  }
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  Future<_BootData>? _f;

  @override
  void initState() {
    super.initState();
    _f = _load();
  }

  Future<_BootData> _load() async {
    final token = await AuthStore.getToken();
    final bio = await AuthStore.getBiometricEnabled();
    return _BootData(token: token, biometricEnabled: bio);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootData>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final token = snap.data?.token;
        if (token == null || token.isEmpty) {
          return const LoginScreen();
        }

        // ✅ garante push mesmo quando já tinha token salvo
        PushService.syncTokenWithRetry(authToken: token);
        PushService.listenTokenRefresh(authToken: token);

        final biometricEnabled = snap.data?.biometricEnabled ?? false;
        if (biometricEnabled) {
          return BiometricGate(
            child: HomeScreen(token: token),
          );
        }

        return HomeScreen(token: token);
      },
    );
  }
}

class _BootData {
  final String? token;
  final bool biometricEnabled;
  const _BootData({
    required this.token,
    required this.biometricEnabled,
  });
}
