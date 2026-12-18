import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/dio_client.dart';
import '../../core/utils/work_reminder_scheduler.dart';
import '../attendance/model.dart';
import '../attendance/provider.dart';
import '../auth/model.dart';
import '../auth/provider.dart';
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

  /// Pesan lokal (pengingat jadwal): tampil sebagai toast animasi, lalu
  /// opsional membuka [route].
  void showLocal(String message, {String? route}) {
    state = state.copyWith(foregroundMessage: message, pendingRoute: route);
  }

  void openRoute(String route) => state = state.copyWith(pendingRoute: route);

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

/// Pengingat jadwal kerja: alarm + notifikasi 5 menit sebelum check-in,
/// saat jam break (hanya bila break aktif), dan saat jam check-out.
/// Ketukan notifikasi membuka Home.
final workReminderProvider = NotifierProvider<WorkReminderController, bool>(
  WorkReminderController.new,
);

class WorkReminderController extends Notifier<bool> {
  static const _leadCheckIn = Duration(minutes: 5);
  static const _defaultBreak = '12:00';
  static const _defaultDays = [1, 2, 3, 4, 5];
  static const _dayNames = {
    'MONDAY': 1,
    'TUESDAY': 2,
    'WEDNESDAY': 3,
    'THURSDAY': 4,
    'FRIDAY': 5,
    'SATURDAY': 6,
    'SUNDAY': 7,
  };

  final _scheduler = WorkReminderScheduler.instance;
  StreamSubscription<String>? _tapSub;
  Timer? _foregroundTimer;
  List<WorkReminder> _reminders = const [];

  @override
  bool build() {
    ref.onDispose(() {
      unawaited(_tapSub?.cancel());
      _foregroundTimer?.cancel();
    });
    ref.listen<AuthStatus>(
      authProvider.select((s) => s.status),
      (_, next) => unawaited(_sync(next)),
      fireImmediately: true,
    );
    return false;
  }

  /// Panggil ulang saat app kembali ke depan agar jadwal tetap segar.
  Future<void> refresh() => _sync(ref.read(authProvider).status);

  Future<void> _sync(AuthStatus status) async {
    if (!_scheduler.isSupported) return;
    final String? launchRoute;
    try {
      launchRoute = await _scheduler.init();
    } on Object catch (error) {
      debugPrint('Inisialisasi notifikasi lokal gagal: $error');
      return;
    }
    _tapSub ??= _scheduler.onTap.listen(
      (route) => ref.read(pushProvider.notifier).openRoute(route),
    );
    if (launchRoute != null) {
      ref.read(pushProvider.notifier).openRoute(launchRoute);
    }
    if (status != AuthStatus.authenticated) {
      _foregroundTimer?.cancel();
      _reminders = const [];
      await _scheduler.cancelAll();
      state = false;
      return;
    }
    try {
      // Minta izin lebih dulu, terlepas dari berhasil/tidaknya ambil jadwal.
      await _scheduler.requestPermissions();
    } on Object catch (error) {
      debugPrint('Permintaan izin notifikasi gagal: $error');
    }
    try {
      final config = await ref.read(attendanceServiceProvider).getConfig();
      _reminders = _buildReminders(config);
      await _scheduler.replaceAll(_reminders);
      _armForegroundTimer();
      state = true;
    } on Object catch (error) {
      debugPrint('Jadwal pengingat gagal disusun: $error');
    }
  }

  List<WorkReminder> _buildReminders(AttendanceConfig config) {
    final raw = config.raw;
    final days = (raw['workingDays'] as List<dynamic>? ?? const [])
        .map((day) => _dayNames[day.toString().toUpperCase()])
        .whereType<int>()
        .toList();
    final workDays = days.isEmpty ? _defaultDays : days;
    final start = _parse(config.startHour);
    final end = _parse(config.endHour);
    final breakTime = config.breakEnabled
        ? _parse(
            (raw['breakStartTime'] ?? raw['breakStart'] ?? _defaultBreak)
                .toString(),
          )
        : null;
    final checkIn = start?.subtract(_leadCheckIn);
    return [
      for (final day in workDays) ...[
        if (checkIn != null && start != null)
          WorkReminder(
            kind: WorkReminderKind.checkIn,
            weekday: _shiftDay(day, checkIn, start),
            hour: checkIn.hour,
            minute: checkIn.minute,
            title: 'Waktunya Check-in',
            body:
                '5 menit lagi jam masuk (${config.startHour}). Ketuk untuk check-in.',
          ),
        if (breakTime != null)
          WorkReminder(
            kind: WorkReminderKind.breakIn,
            weekday: day,
            hour: breakTime.hour,
            minute: breakTime.minute,
            title: 'Waktunya Istirahat',
            body: 'Jam break dimulai. Ketuk untuk break-in.',
          ),
        if (end != null)
          WorkReminder(
            kind: WorkReminderKind.checkOut,
            weekday: day,
            hour: end.hour,
            minute: end.minute,
            title: 'Waktunya Check-out',
            body:
                'Jam kerja selesai (${config.endHour}). Ketuk untuk check-out.',
          ),
      ],
    ];
  }

  /// Pengingat check-in 5 menit sebelum jam 00:0x jatuh di hari sebelumnya.
  int _shiftDay(int day, DateTime reminder, DateTime start) =>
      reminder.day == start.day ? day : (day == 1 ? 7 : day - 1);

  DateTime? _parse(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return DateTime(2000, 1, 2, hour, minute);
  }

  /// Saat app terbuka, tampilkan toast animasi + buka Home tepat waktu.
  void _armForegroundTimer() {
    _foregroundTimer?.cancel();
    final now = DateTime.now();
    WorkReminder? next;
    Duration? wait;
    for (final reminder in _reminders) {
      var at = DateTime(
        now.year,
        now.month,
        now.day,
        reminder.hour,
        reminder.minute,
      );
      while (at.weekday != reminder.weekday || !at.isAfter(now)) {
        at = at.add(const Duration(days: 1));
      }
      final diff = at.difference(now);
      if (wait == null || diff < wait) {
        wait = diff;
        next = reminder;
      }
    }
    if (next == null || wait == null) return;
    final reminder = next;
    _foregroundTimer = Timer(wait, () {
      ref
          .read(pushProvider.notifier)
          .showLocal(
            '${reminder.title} — ${reminder.body}',
            route: WorkReminderScheduler.homeRoute,
          );
      _armForegroundTimer();
    });
  }
}
