import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class DailyReminderSlot {
  final int id;
  final int hour;
  final int minute;
  final bool enabled;

  const DailyReminderSlot({
    required this.id,
    required this.hour,
    required this.minute,
    this.enabled = true,
  });

  String get formatted24h =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  DailyReminderSlot copyWith({
    int? id,
    int? hour,
    int? minute,
    bool? enabled,
  }) {
    return DailyReminderSlot(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };

  factory DailyReminderSlot.fromMap(Map<String, dynamic> map) {
    return DailyReminderSlot(
      id: map['id'] as int,
      hour: map['hour'] as int,
      minute: map['minute'] as int,
      enabled: (map['enabled'] as bool?) ?? true,
    );
  }
}

class ReminderSettings {
  final bool masterEnabled;
  final List<DailyReminderSlot> slots;

  const ReminderSettings({
    required this.masterEnabled,
    required this.slots,
  });

  factory ReminderSettings.defaults() {
    return const ReminderSettings(
      masterEnabled: true,
      slots: [
        DailyReminderSlot(id: 1001, hour: 20, minute: 0, enabled: true),
      ],
    );
  }
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'nihongopace_daily_reminder';
  static const String _channelName = 'Pengingat Belajar Harian';
  static const String _channelDesc =
      'Notifikasi pengingat belajar Kanji & Bunpou harian NihongoPace';

  static const String _actionOpenLearning = 'open_learning';
  static const String _prefEnabledKey = 'reminder_master_enabled';
  static const String _prefSlotsKey = 'reminder_slots_json';

  static bool _initialized = false;
  static VoidCallback? _onOpenLearning;

  /// Inisialisasi plugin notifikasi lokal + timezone perangkat.
  static Future<void> init({VoidCallback? onOpenLearning}) async {
    _onOpenLearning = onOpenLearning;
    if (_initialized) return;

    _configureLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    _initialized = true;

    // Jika aplikasi dibuka langsung dari notifikasi (cold start), tunggu frame pertama agar Navigator siap
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
      final response = launchDetails.notificationResponse;
      if (response != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleNotificationResponse(response);
        });
      }
    }

    // Minta izin & sinkronkan jadwal secara non-blocking agar startup instan
    Future<void>.microtask(() async {
      await _requestAndroidPermissions();
      final saved = await loadSettings();
      if (saved.masterEnabled) {
        await applySettings(saved);
      }
    });
  }

  static void _handleNotificationResponse(NotificationResponse response) {
    if (response.payload == _actionOpenLearning ||
        response.actionId == _actionOpenLearning) {
      _onOpenLearning?.call();
    }
  }

  static void _configureLocalTimezone() {
    tz_data.initializeTimeZones();
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;

    const preferredByOffsetHours = <int, String>{
      7: 'Asia/Jakarta',
      8: 'Asia/Makassar',
      9: 'Asia/Jayapura',
    };

    final offsetHours = DateTime.now().timeZoneOffset.inHours;
    final preferredName = preferredByOffsetHours[offsetHours];
    if (preferredName != null &&
        tz.timeZoneDatabase.locations.containsKey(preferredName)) {
      tz.setLocalLocation(tz.getLocation(preferredName));
      return;
    }

    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.currentTimeZone.offset == offsetMs) {
        tz.setLocalLocation(location);
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
  }

  static Future<bool> _requestAndroidPermissions() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return false;

    final notifGranted = await androidPlugin.requestNotificationsPermission();
    await androidPlugin.requestExactAlarmsPermission();
    return notifGranted ?? true;
  }

  static NotificationDetails _buildNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          _actionOpenLearning,
          'Mulai Belajar',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );
    return const NotificationDetails(android: androidDetails);
  }

  /// Jadwalkan 1 pengingat harian berulang pada [hour]:[minute] (format 24 jam).
  static Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
    int id = 1001,
    String title = 'Waktunya latihan NihongoPace!',
    String body = 'Luangkan 5 menit untuk menjaga streak & ulas Kanji hari ini.',
  }) async {
    if (!_initialized) {
      await init(onOpenLearning: _onOpenLearning);
    }

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _buildNotificationDetails(),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: _actionOpenLearning,
    );
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  static Future<void> showTestNotification() async {
    if (!_initialized) {
      await init(onOpenLearning: _onOpenLearning);
    }
    await _plugin.show(
      9999,
      'Waktunya 5 menit latihan NihongoPace!',
      'Ketuk "Mulai Belajar" untuk langsung membuka sesi Flashcard & Kuis.',
      _buildNotificationDetails(),
      payload: _actionOpenLearning,
    );
  }

  /// Memuat pengaturan pengingat dari SharedPreferences.
  static Future<ReminderSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool(_prefEnabledKey) ?? true;
    final rawSlots = prefs.getString(_prefSlotsKey);

    if (rawSlots == null || rawSlots.isEmpty) {
      return ReminderSettings.defaults();
    }

    try {
      final decoded = jsonDecode(rawSlots) as List<dynamic>;
      final slots = decoded
          .map((e) => DailyReminderSlot.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (slots.isEmpty) {
        return ReminderSettings.defaults();
      }
      return ReminderSettings(masterEnabled: masterEnabled, slots: slots);
    } catch (_) {
      return ReminderSettings.defaults();
    }
  }

  /// Menyimpan pengaturan ke SharedPreferences dan menjadwalkan ulang notifikasi.
  static Future<void> saveAndApplySettings(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabledKey, settings.masterEnabled);
    await prefs.setString(
      _prefSlotsKey,
      jsonEncode(settings.slots.map((s) => s.toMap()).toList()),
    );
    await applySettings(settings);
  }

  static Future<void> applySettings(ReminderSettings settings) async {
    await cancelAll();
    if (!settings.masterEnabled) return;

    for (final slot in settings.slots) {
      if (!slot.enabled) continue;
      await scheduleDailyReminder(
        id: slot.id,
        hour: slot.hour,
        minute: slot.minute,
      );
    }
  }
}
