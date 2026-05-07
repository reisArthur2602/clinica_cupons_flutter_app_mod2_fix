import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> debugPrintFcmToken() async {
  final fm = FirebaseMessaging.instance;

  await fm.requestPermission();

  final token = await fm.getToken();
  // ignore: avoid_print
  print("FCM TOKEN => $token");
}
