import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Jenis pengingat jadwal kerja.
enum WorkReminderKind { checkIn, breakIn, checkOut }

/// Satu pengingat mingguan: hari (1 = Senin … 7 = Minggu) + jam:menit.
class WorkReminder {
  const WorkReminder({
    required this.kind,
    required this.weekday,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
  });

  final WorkReminderKind kind;
  final int weekday;
  final int hour;
  final int minute;
  final String title;
  final String body;

  /// ID unik per jenis + hari agar jadwal ulang menimpa yang lama.
  int get id => 7000 + kind.index * 10 + weekday;
}

/// Pembungkus flutter_local_notifications untuk alarm jadwal kerja.
/// Tanpa state aplikasi; keputusan jadwal ada di notification/provider.dart.
class WorkReminderScheduler {
  WorkReminderScheduler._();

  static final instance = WorkReminderScheduler._();

  /// Rute yang dibuka saat notifikasi pengingat diketuk.
  static const homeRoute = '/dashboard';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  bool _ready = false;

  /// Payload (rute) dari notifikasi yang diketuk saat app berjalan.
  Stream<String> get onTap => _taps.stream;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const _channel = AndroidNotificationDetails(
    'work_schedule_alarm',
    'Pengingat Jadwal Kerja',
    channelDescription: 'Alarm check-in, break, dan check-out',
    importance: Importance.max,
    priority: Priority.high,
    category: AndroidNotificationCategory.alarm,
    audioAttributesUsage: AudioAttributesUsage.alarm,
    playSound: true,
    enableVibration: true,
    ticker: 'Pengingat jadwal kerja',
  );

  static const _details = NotificationDetails(
    android: _channel,
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );

  /// Inisialisasi plugin + zona waktu. Mengembalikan rute bila app dibuka
  /// dari ketukan notifikasi (cold start).
  Future<String?> init() async {
    if (!isSupported || _ready) return null;
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (route != null && route.startsWith('/')) _taps.add(route);
      },
    );
    _ready = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final payload = launch?.notificationResponse?.payload;
    return launch?.didNotificationLaunchApp == true &&
            payload != null &&
            payload.startsWith('/')
        ? payload
        : null;
  }

  bool _permissionsAsked = false;

  /// Minta izin notifikasi + alarm tepat (sekali per sesi aplikasi).
  Future<void> requestPermissions() async {
    if (!_ready || _permissionsAsked) return;
    _permissionsAsked = true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    if (await android?.canScheduleExactNotifications() == false) {
      await android?.requestExactAlarmsPermission();
    }
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  }

  /// Ganti semua pengingat dengan daftar baru (berulang tiap minggu).
  Future<void> replaceAll(List<WorkReminder> reminders) async {
    if (!_ready) return;
    await cancelAll();
    for (final reminder in reminders) {
      await _schedule(reminder);
    }
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  Future<void> _schedule(WorkReminder reminder) async {
    final date = _nextInstance(reminder);
    try {
      await _zoned(reminder, date, AndroidScheduleMode.exactAllowWhileIdle);
    } on PlatformException {
      // Izin alarm tepat ditolak: tetap jadwalkan (bisa meleset beberapa menit).
      await _zoned(reminder, date, AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  Future<void> _zoned(
    WorkReminder reminder,
    tz.TZDateTime date,
    AndroidScheduleMode mode,
  ) => _plugin.zonedSchedule(
    id: reminder.id,
    scheduledDate: date,
    notificationDetails: _details,
    androidScheduleMode: mode,
    title: reminder.title,
    body: reminder.body,
    payload: homeRoute,
    matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
  );

  tz.TZDateTime _nextInstance(WorkReminder reminder) {
    final now = tz.TZDateTime.now(tz.local);
    var date = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      reminder.hour,
      reminder.minute,
    );
    while (date.weekday != reminder.weekday || !date.isAfter(now)) {
      date = date.add(const Duration(days: 1));
    }
    return date;
  }
}
