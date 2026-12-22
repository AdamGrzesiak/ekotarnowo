import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String channelId = 'ekotarnowo_pickups';
  static const String channelName = 'Przypomnienia o odbiorze odpadów';
  static const String channelDesc =
      'Powiadomienia o zbliżających się terminach odbioru odpadów w Gminie Tarnowo Podgórne.';

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Warsaw'));
    } catch (_) {
      // Fallback if timezone DB already loaded
    }

    if (kIsWeb) {
      _initialized = true;
      return;
    }

    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return true;
    await initialize();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        final granted = await androidImpl.requestNotificationsPermission();
        return granted ?? true;
      }
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosImpl != null) {
        final granted = await iosImpl.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? true;
      }
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Pure deterministic calculation of all reminder timestamps for upcoming pickups.
  static List<ScheduledReminderPreview> computePlannedReminders({
    required List<CollectionDay> schedule,
    required NotificationConfig config,
    required String locationLabel,
    DateTime? now,
    int maxTotal = 60,
  }) {
    if (!config.enabled || config.enabledFractions.isEmpty) {
      return const [];
    }
    final referenceNow = now ?? DateTime.now();
    final planned = <ScheduledReminderPreview>[];
    int nextId = 1000;

    bool isInQuietHours(DateTime dt) {
      if (!config.quietHoursEnabled) return false;
      final h = dt.hour;
      if (config.quietStartHour > config.quietEndHour) {
        return h >= config.quietStartHour || h < config.quietEndHour;
      }
      return h >= config.quietStartHour && h < config.quietEndHour;
    }

    for (final day in schedule) {
      final matchingItems = day.items
          .where((item) => config.enabledFractions.contains(item.fraction))
          .toList();
      if (matchingItems.isEmpty) continue;

      final cutoff = DateTime(day.date.year, day.date.month, day.date.day, 7, 0);
      if (cutoff.isBefore(referenceNow)) continue;

      final fractions = matchingItems.map((e) => e.fraction).toList();
      final summary = day.summaryLabel(only: config.enabledFractions);
      final addedTimes = <DateTime>{};

      void addCandidate(DateTime fireAt, {required bool isMorningFinal}) {
        if (!fireAt.isAfter(referenceNow)) return;
        if (!fireAt.isBefore(cutoff)) return;
        if (addedTimes.contains(fireAt)) return;
        addedTimes.add(fireAt);

        final daysLeft = TpKom2026Data.dayDifference(fireAt, day.date);
        final whenWord = daysLeft == 0
            ? 'Dziś do 7:00'
            : daysLeft == 1
                ? 'Jutro odbiór'
                : 'Za $daysLeft dni odbiór';

        final title = isMorningFinal
            ? 'Dziś odbiór odpadów: $summary'
            : '$whenWord: $summary';

        final bioNote = fractions.contains(WasteFraction.bio)
            ? ' BIO wyłącznie z pojemników.'
            : '';
        final body =
            '$locationLabel · ${TpKom2026Data.formatPolishDate(day.date, withYear: false)}. Wystaw przed posesję do 7:00.$bioNote';

        planned.add(
          ScheduledReminderPreview(
            id: nextId++,
            fireAt: fireAt,
            pickupDate: day.date,
            title: title,
            body: body,
            fractions: fractions,
            isMorningFinal: isMorningFinal,
          ),
        );
      }

      // 1. Primary lead-time notification(s)
      final firstDate = day.date.subtract(Duration(days: config.daysBefore));
      final firstAt = DateTime(
        firstDate.year,
        firstDate.month,
        firstDate.day,
        config.hour,
        config.minute,
      );

      switch (config.repeatFrequency) {
        case RepeatFrequency.once:
          addCandidate(firstAt, isMorningFinal: false);
          break;

        case RepeatFrequency.every2Hours:
        case RepeatFrequency.every3Hours:
        case RepeatFrequency.every6Hours:
          final stepHours = config.repeatFrequency == RepeatFrequency.every2Hours
              ? 2
              : config.repeatFrequency == RepeatFrequency.every3Hours
                  ? 3
                  : 6;
          var cursor = firstAt;
          int scheduledForEvent = 0;
          int safety = 0;
          while (scheduledForEvent < config.maxRepeats &&
              cursor.isBefore(cutoff) &&
              safety < 40) {
            safety++;
            if (!isInQuietHours(cursor)) {
              if (cursor.isAfter(referenceNow)) {
                addCandidate(cursor, isMorningFinal: false);
                scheduledForEvent++;
              } else {
                // Count already-passed slots as elapsed or skip forward
                scheduledForEvent++;
              }
            }
            cursor = cursor.add(Duration(hours: stepHours));
          }
          break;

        case RepeatFrequency.dailyUntilPickup:
          final startDays = config.daysBefore == 0 ? 0 : config.daysBefore;
          for (int d = startDays; d >= 1; d--) {
            final targetDay = day.date.subtract(Duration(days: d));
            final fire = DateTime(
              targetDay.year,
              targetDay.month,
              targetDay.day,
              config.hour,
              config.minute,
            );
            addCandidate(fire, isMorningFinal: false);
          }
          if (startDays == 0) {
            addCandidate(firstAt, isMorningFinal: false);
          }
          break;
      }

      // 2. Morning-of final reminder (e.g., 06:15 on pickup day)
      if (config.morningOfReminder) {
        final morningAt = DateTime(
          day.date.year,
          day.date.month,
          day.date.day,
          config.morningHour,
          config.morningMinute,
        );
        addCandidate(morningAt, isMorningFinal: true);
      }
    }

    planned.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    if (planned.length > maxTotal) {
      return planned.sublist(0, maxTotal);
    }
    return planned;
  }

  /// Sync OS-level scheduled notifications with the user's current settings.
  Future<List<ScheduledReminderPreview>> syncSchedule({
    required List<CollectionDay> schedule,
    required NotificationConfig config,
    required String locationLabel,
    DateTime? now,
  }) async {
    await initialize();
    final planned = computePlannedReminders(
      schedule: schedule,
      config: config,
      locationLabel: locationLabel,
      now: now,
    );

    if (kIsWeb || !_initialized) {
      return planned;
    }

    try {
      await _plugin.cancelAll();
      if (!config.enabled) return planned;

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      final location = tz.local;
      for (final item in planned) {
        final tzDate = tz.TZDateTime(
          location,
          item.fireAt.year,
          item.fireAt.month,
          item.fireAt.day,
          item.fireAt.hour,
          item.fireAt.minute,
        );
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {
      // Safe fallback in unit tests or unsupported desktop hosts
    }

    return planned;
  }

  Future<bool> showTestNotification({
    required String locationLabel,
    required CollectionDay? nextDay,
  }) async {
    await initialize();
    final title = nextDay != null
        ? 'Test EkoTarnowo · ${nextDay.summaryLabel()}'
        : 'Test powiadomień EkoTarnowo';
    final body = nextDay != null
        ? '$locationLabel · Najbliższy odbiór: ${TpKom2026Data.formatPolishDate(nextDay.date, withYear: false)} (wystaw do 7:00).'
        : 'Powiadomienia działają poprawnie dla $locationLabel.';

    if (kIsWeb || !_initialized) return true;

    try {
      await _plugin.show(
        id: 99999,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDesc,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> showScheduleUpdatedNotification({
    required String version,
    required int year,
  }) async {
    await initialize();
    if (kIsWeb || !_initialized) return;
    try {
      await _plugin.show(
        id: 99998,
        title: 'Zaktualizowano harmonogram EkoTarnowo ($year)',
        body:
            'Pobrano nową wersję harmonogramu ($version). Twoje przypomnienia i widget zostały automatycznie zaktualizowane.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDesc,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
      );
    } catch (_) {
      // Safe no-op
    }
  }
}
