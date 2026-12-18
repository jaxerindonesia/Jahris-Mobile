import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import '../../core/storage/secure_storage.dart';
import '../../core/utils/validators.dart';
import '../face/model.dart';
import '../face/provider.dart';
import '../notification/provider.dart';
import 'model.dart';
import 'service.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  if (Env.useMock) return const MockAuthService();
  return ApiAuthService(
    ref.watch(dioProvider),
    ref.watch(secureStorageProvider),
  );
});

/// `true` setelah splash selesai; dipakai router agar splash selalu tampil
/// sekali di awal, walau aplikasi dibuka langsung di URL lain (web).
final splashDoneProvider = NotifierProvider<SplashDoneNotifier, bool>(
  SplashDoneNotifier.new,
);

class SplashDoneNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markDone() => state = true;
}

final loginFormProvider = NotifierProvider<LoginFormNotifier, LoginFormState>(
  LoginFormNotifier.new,
);

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class LoginFormNotifier extends Notifier<LoginFormState> {
  @override
  LoginFormState build() => const LoginFormState();

  void setEmail(String value) => state = state.copyWith(email: value);
  void setPassword(String value) => state = state.copyWith(password: value);
  void clearPassword() => state = state.copyWith(password: '');
  void setRememberMe(bool value) => state = state.copyWith(rememberMe: value);
  void togglePassword() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    ref.listen<int>(sessionExpiryProvider, (previous, next) {
      if (previous != null && next > previous) {
        state = const AuthState.unauthenticated(
          errorMessage: 'Sesi telah berakhir. Silakan masuk kembali.',
        );
      }
    });
    Future<void>.microtask(restoreSession);
    return const AuthState.checking();
  }

  /// Batas waktu total pemulihan sesi agar splash tidak pernah macet.
  static const _restoreTimeout = Duration(seconds: 25);

  Future<void> restoreSession() async {
    final storage = ref.read(secureStorageProvider);
    try {
      final next = await _restore(storage).timeout(_restoreTimeout);
      state = next;
    } on Object {
      // Storage web bisa gagal dibaca setelah refresh, atau jaringan macet.
      // Apa pun penyebabnya, status wajib keluar dari `checking`.
      try {
        await storage.clearSession();
      } on Object {
        // Abaikan: storage memang sedang bermasalah.
      }
      state = const AuthState.unauthenticated(
        errorMessage: 'Sesi telah berakhir. Silakan masuk kembali.',
      );
    }
  }

  /// Sesi otomatis berakhir bila aplikasi tidak dibuka selama ini.
  static const idleTimeout = Duration(minutes: 30);

  /// Catat waktu terakhir aplikasi aktif (dipanggil saat app ke background).
  Future<void> markActive() async {
    if (state.status != AuthStatus.authenticated) return;
    await ref.read(secureStorageProvider).writeLastActive(DateTime.now());
  }

  /// Dipanggil saat app kembali ke depan: logout bila sudah lewat batas.
  Future<void> checkIdle() async {
    if (state.status != AuthStatus.authenticated) return;
    final last = await ref.read(secureStorageProvider).readLastActive();
    if (last != null && DateTime.now().difference(last) > idleTimeout) {
      await logout();
      state = const AuthState.unauthenticated(
        errorMessage:
            'Sesi berakhir karena tidak aktif. Silakan masuk kembali.',
      );
    }
  }

  Future<AuthState> _restore(SecureStorage storage) async {
    // Install baru/ulang: buang sesi lama yang mungkin tersisa
    // (Keychain iOS atau backup Android).
    if (await storage.consumeFirstLaunch()) {
      await storage.clearSession();
      return const AuthState.unauthenticated();
    }
    final lastActive = await storage.readLastActive();
    if (lastActive != null &&
        DateTime.now().difference(lastActive) > idleTimeout) {
      await storage.clearSession();
      return const AuthState.unauthenticated(
        errorMessage:
            'Sesi berakhir karena tidak aktif. Silakan masuk kembali.',
      );
    }
    final rememberMe = await storage.readRememberMe();
    final hasCookieSession = await storage.hasCookieSession();
    if (!rememberMe || !hasCookieSession) {
      await storage.clearSession();
      return const AuthState.unauthenticated();
    }
    final user = await ref.read(authServiceProvider).me();
    return AuthState.authenticated(
      user,
      requiresFaceEnrollment: await _requiresEnrollment(user),
      requiresPasswordChange: user.mustChangePassword,
    );
  }

  Future<void> login() async {
    final form = ref.read(loginFormProvider);
    final emailError = Validators.email(form.email);
    final passwordError = Validators.password(form.password);
    if (emailError != null || passwordError != null) {
      state = AuthState.unauthenticated(
        errorMessage: emailError ?? passwordError,
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final session = await ref
          .read(authServiceProvider)
          .login(
            email: form.email.trim(),
            password: form.password,
            rememberMe: form.rememberMe,
          );
      await ref
          .read(secureStorageProvider)
          .saveCookieSession(rememberMe: form.rememberMe);
      await ref.read(secureStorageProvider).writeLastActive(DateTime.now());
      state = AuthState.authenticated(
        session.user,
        requiresFaceEnrollment: await _requiresEnrollment(session.user),
        requiresPasswordChange: session.user.mustChangePassword,
      );
    } on DioException catch (error) {
      state = AuthState.unauthenticated(errorMessage: _dioMessage(error));
    } catch (_) {
      state = const AuthState.unauthenticated(
        errorMessage: 'Tidak dapat masuk. Periksa koneksi dan coba lagi.',
      );
    } finally {
      ref.read(loginFormProvider.notifier).clearPassword();
    }
  }

  /// Meminta kode reset ke email. Mengembalikan `resetToken` bila berhasil.
  Future<String?> forgotPassword() async {
    final email = ref.read(loginFormProvider).email.trim();
    final error = Validators.email(email);
    if (error != null) {
      state = AuthState.unauthenticated(errorMessage: error);
      return null;
    }
    try {
      return await ref.read(authServiceProvider).forgotPassword(email);
    } on Exception catch (error) {
      state = AuthState.unauthenticated(
        errorMessage: networkErrorMessage(
          error,
          fallback: 'Permintaan reset password gagal dikirim.',
        ),
      );
      return null;
    }
  }

  /// Reset password dengan kode OTP. Mengembalikan pesan error, atau null
  /// bila berhasil.
  Future<String?> resetPassword({
    required String resetToken,
    required String code,
    required String newPassword,
    required String confirmation,
  }) async {
    if (!RegExp(r'^\d{6}$').hasMatch(code.trim())) {
      return 'Kode reset wajib 6 digit angka.';
    }
    if (newPassword != confirmation) {
      return 'Konfirmasi password tidak sama.';
    }
    try {
      await ref
          .read(authServiceProvider)
          .resetPassword(
            resetToken: resetToken,
            code: code.trim(),
            newPassword: newPassword,
          );
      return null;
    } on StateError catch (error) {
      return error.message;
    } on Exception catch (error) {
      return networkErrorMessage(error, fallback: 'Reset password gagal.');
    }
  }

  Future<void> logout() async {
    final storage = ref.read(secureStorageProvider);
    try {
      // Hapus token push selagi sesi masih valid agar HP ini tidak lagi
      // menerima notifikasi akun yang keluar.
      await ref.read(pushProvider.notifier).detach();
      await ref.read(authServiceProvider).logout(null);
    } finally {
      await storage.clearSession();
      state = const AuthState.unauthenticated();
    }
  }

  void replaceUser(AuthUser user) {
    if (state.status == AuthStatus.authenticated) {
      state = AuthState.authenticated(
        user,
        requiresFaceEnrollment: state.requiresFaceEnrollment,
        requiresPasswordChange: state.requiresPasswordChange,
      );
    }
  }

  void resolveFaceEnrollment() {
    if (state.status == AuthStatus.authenticated) {
      state = state.copyWith(requiresFaceEnrollment: false);
    }
  }

  Future<String?> changeRequiredPassword({
    required String currentPassword,
    required String newPassword,
    required String confirmation,
  }) async {
    final user = state.user;
    if (user == null) return 'Sesi pengguna tidak tersedia.';
    final passwordError = Validators.employeePassword(newPassword);
    final confirmationError = Validators.passwordConfirmation(
      confirmation,
      newPassword,
    );
    if (passwordError != null || confirmationError != null) {
      return passwordError ?? confirmationError;
    }
    try {
      await ref
          .read(authServiceProvider)
          .changeRequiredPassword(
            email: user.email,
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      final updatedUser = user.copyWith(mustChangePassword: false);
      state = AuthState.authenticated(
        updatedUser,
        requiresFaceEnrollment: state.requiresFaceEnrollment,
        requiresPasswordChange: false,
      );
      return null;
    } catch (_) {
      return 'Password gagal diubah. Periksa password saat ini.';
    }
  }

  Future<bool> _requiresEnrollment(AuthUser user) async {
    if (user.role.toLowerCase().contains('admin')) return false;
    try {
      final status = await ref.read(faceServiceProvider).status(user.id);
      return status.status != FaceEnrollmentStatus.sudah;
    } catch (_) {
      // Akun karyawan dapat tidak memiliki izin membaca GET /users/:id.
      // Status yang tidak dapat dibaca bukan berarti wajah belum terdaftar;
      // keputusan final tetap diberikan /face-recognition/verify.
      return false;
    }
  }

  String _dioMessage(DioException error) {
    if (error.response?.statusCode == 401) {
      return 'Email atau password salah.';
    }
    return dioErrorMessage(error);
  }
}
