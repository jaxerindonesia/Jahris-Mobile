import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'env.dart';

/// Opsi Firebase dari `--dart-define`; null bila belum dikonfigurasi
/// sehingga aplikasi tetap berjalan tanpa push notification.
FirebaseOptions? firebaseOptions() {
  if (kIsWeb) return null;
  final ios = defaultTargetPlatform == TargetPlatform.iOS;
  final apiKey = ios ? Env.firebaseIosApiKey : Env.firebaseAndroidApiKey;
  final appId = ios ? Env.firebaseIosAppId : Env.firebaseAndroidAppId;
  if (apiKey.isEmpty ||
      appId.isEmpty ||
      Env.firebaseProjectId.isEmpty ||
      Env.firebaseSenderId.isEmpty) {
    return null;
  }
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: Env.firebaseSenderId,
    projectId: Env.firebaseProjectId,
    iosBundleId: ios && Env.firebaseIosBundleId.isNotEmpty
        ? Env.firebaseIosBundleId
        : null,
  );
}

bool _initialized = false;

/// Apakah Firebase sudah aktif (dipakai modul notifikasi).
bool get isFirebaseReady => _initialized;

/// Dipanggil sekali di `main()` sebelum `runApp`.
Future<void> initFirebase() async {
  final options = firebaseOptions();
  if (options == null || Env.useMock) return;
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    _initialized = true;
  } on Exception catch (error) {
    debugPrint('Firebase gagal diinisialisasi: $error');
  }
}

/// Pesan saat aplikasi di background/terminated: notifikasi sistem sudah
/// ditampilkan oleh FCM, cukup pastikan Firebase siap.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  final options = firebaseOptions();
  if (options != null && Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: options);
  }
}
