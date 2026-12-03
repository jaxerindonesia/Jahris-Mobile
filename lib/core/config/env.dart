import 'package:flutter/foundation.dart';

abstract final class Env {
  static final customerServiceUrl = Uri.https('wa.me', '/6281511496687');
  static const supportWhatsappDisplay = '081511496687';
  static const supportEmail = 'support@jahris.id';
  static final supportEmailUrl = Uri(
    scheme: 'mailto',
    path: supportEmail,
    query: 'subject=Bantuan%20JAHRIS',
  );

  static const _configuredApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    if (_configuredApiBaseUrl.isNotEmpty) return _configuredApiBaseUrl;

    return kIsWeb
        ? 'http://localhost:3000/dev-api'
        : 'https://dev.jahris.id/api';
  }

  static const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: false);

  static const mockFaceVerifyResult = String.fromEnvironment(
    'MOCK_FACE_VERIFY',
    defaultValue: 'success',
  );

  // Firebase (push notification). Diisi lewat --dart-define atau
  // --dart-define-from-file=firebase.json; kosong = push nonaktif.
  // Nilai diambil dari google-services.json / GoogleService-Info.plist.
  static const firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const firebaseSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const firebaseAndroidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
  );
  static const firebaseAndroidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );
  static const firebaseIosApiKey = String.fromEnvironment(
    'FIREBASE_IOS_API_KEY',
  );
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
  );
}
