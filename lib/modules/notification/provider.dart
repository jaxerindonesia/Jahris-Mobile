import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import 'model.dart';
import 'service.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  if (Env.useMock) return MockNotificationService();
  return ApiNotificationService(ref.watch(dioProvider));
});

final pushServiceProvider = Provider<PushService>((_) => const PushService());

/// Status push notification perangkat ini.
class PushState {
  const PushState({
    this.registered = false,
    this.token,
    this.pendingRoute,
    this.foregroundMessage,
  });

  final bool registered;
  final String? token;

  /// Rute dari notifikasi yang diketuk; dibuka oleh router lalu dikosongkan.
  final String? pendingRoute;

  /// Judul + isi push yang masuk saat aplikasi terbuka (untuk snackbar).
  final String? foregroundMessage;

  PushState copyWith({
    bool? registered,
    String? token,
    String? pendingRoute,
    bool clearRoute = false,
    String? foregroundMessage,
    bool clearMessage = false,
  }) => PushState(
    registered: registered ?? this.registered,
    token: token ?? this.token,
    pendingRoute: clearRoute ? null : pendingRoute ?? this.pendingRoute,
    foregroundMessage: clearMessage
        ? null
        : foregroundMessage ?? this.foregroundMessage,
  );
}

final pushProvider = NotifierProvider<PushController, PushState>(
  PushController.new,
);

/// Mengelola token FCM: daftar ke backend saat login, hapus saat logout,
/// dan meneruskan ketukan notifikasi ke router.
class PushController extends Notifier<PushState> {
  final List<StreamSubscription<Object?>> _subscriptions = [];

  @override
  PushState build() {
    ref.onDispose(_cancel);
    return const PushState();
  }

  /// Dipanggil saat pengguna berhasil login.
  Future<void> attach() async {
    final push = ref.read(pushServiceProvider);
    if (!push.isAvailable || _subscriptions.isNotEmpty) return;
    _subscriptions
      ..add(push.onToken.listen(_registerToken))
      ..add(push.onForegroundMessage.listen(_onForeground))
      ..add(push.onMessageOpened.listen(_openFromMessage));
    try {
      final initial = await push.initialMessage();
      if (initial != null) _openFromMessage(initial);
      await push.register();
    } on Exception catch (error) {
      debugPrint('Registrasi push gagal: $error');
    }
  }

  /// Dipanggil sebelum logout (sesi masih valid untuk DELETE /devices).
  Future<void> detach() async {
    final token = state.token;
    _cancel();
    state = const PushState();
    if (token == null) return;
    try {
      await ref.read(notificationServiceProvider).unregisterDevice(token);
      await ref.read(pushServiceProvider).unregister();
    } on Exception catch (error) {
      debugPrint('Hapus token push gagal: $error');
    }
  }

  void consumeRoute() => state = state.copyWith(clearRoute: true);

  void consumeMessage() => state = state.copyWith(clearMessage: true);

  Future<void> _registerToken(String token) async {
    try {
      await ref
          .read(notificationServiceProvider)
          .registerDevice(
            token: token,
            platform: Platform.isIOS ? 'ios' : 'android',
          );
      state = state.copyWith(registered: true, token: token);
    } on Exception catch (error) {
      debugPrint('POST /devices gagal: $error');
    }
  }

  void _onForeground(RemoteMessage message) {
    ref.invalidate(notificationProvider);
    final title = message.notification?.title;
    final body = message.notification?.body;
    if (title == null && body == null) return;
    state = state.copyWith(
      foregroundMessage: [title, body].whereType<String>().join(' — '),
    );
  }

  void _openFromMessage(RemoteMessage message) {
    ref.invalidate(notificationProvider);
    final route = message.data['route'];
    state = state.copyWith(
      pendingRoute: route is String && route.startsWith('/')
          ? route
          : '/notifications',
    );
  }

  void _cancel() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }
}

final notificationProvider =
    AsyncNotifierProvider<NotificationController, NotificationState>(
      NotificationController.new,
    );

class NotificationController extends AsyncNotifier<NotificationState> {
  static const _limit = 10;
  @override
  Future<NotificationState> build() async {
    final page = await ref
        .read(notificationServiceProvider)
        .list(limit: _limit);
    return NotificationState(
      items: page.items,
      page: page.page,
      total: page.total,
      hasMore: page.hasMore,
      deviceRegistered:
          Env.useMock || ref.watch(pushProvider.select((s) => s.registered)),
    );
  }

  Future<void> refresh() async {
    final current = state.value;
    if (current == null) return;
    final page = await ref
        .read(notificationServiceProvider)
        .list(limit: _limit);
    state = AsyncData(
      current.copyWith(
        items: page.items,
        page: 1,
        total: page.total,
        hasMore: page.hasMore,
        clearMessage: true,
      ),
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore) return;
    final page = await ref
        .read(notificationServiceProvider)
        .list(page: current.page + 1, limit: _limit);
    state = AsyncData(
      current.copyWith(
        items: [...current.items, ...page.items],
        page: page.page,
        total: page.total,
        hasMore: page.hasMore,
      ),
    );
  }

  Future<void> markRead(String id) async {
    final current = state.value;
    if (current == null) return;
    await ref.read(notificationServiceProvider).markRead(id);
    state = AsyncData(
      current.copyWith(
        items: [
          for (final item in current.items)
            if (item.id == id) item.copyWith(isRead: true) else item,
        ],
      ),
    );
  }

  Future<void> markAllRead() async {
    final current = state.value;
    if (current == null) return;
    await ref.read(notificationServiceProvider).markAllRead();
    state = AsyncData(
      current.copyWith(
        items: current.items
            .map((item) => item.copyWith(isRead: true))
            .toList(),
        message: 'Semua notifikasi ditandai telah dibaca.',
      ),
    );
  }
}
