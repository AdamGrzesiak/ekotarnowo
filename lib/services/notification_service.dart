import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/schedule_dataset.dart';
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

  static const String announcementChannelId = 'ekotarnowo_announcements_v2';
  static const String announcementChannelName = 'Komunikaty TP-KOM';
  static const String announcementChannelDesc =
      'Ważne komunikaty i ogłoszenia publikowane przez TP-KOM dla mieszkańców.';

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
      const androidSettings = AndroidInitializationSettings('ic_stat_ekotarnowo');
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
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDesc,
            importance: Importance.high,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            announcementChannelId,
            announcementChannelName,
            description: announcementChannelDesc,
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
      }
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

  /// Pure deterministic calculation of all reminder timestamps for upcoming pickups
  /// plus optional custom monthly reminders.
  static List<ScheduledReminderPreview> computePlannedReminders({
    required List<CollectionDay> schedule,
    required NotificationConfig config,
    required String locationLabel,
    DateTime? now,
    int maxTotal = 60,
  }) {
    if (!config.enabled && !config.customMonthlyEnabled) {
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

    if (config.enabled && config.enabledFractions.isNotEmpty) {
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
            while (cursor.isBefore(cutoff) &&
                scheduledForEvent < config.maxRepeats &&
                safety < 24) {
              safety++;
              if (scheduledForEvent == 0 || !isInQuietHours(cursor)) {
                if (cursor.isAfter(referenceNow)) {
                  addCandidate(cursor, isMorningFinal: false);
                  scheduledForEvent++;
                }
              }
              cursor = cursor.add(Duration(hours: stepHours));
            }
            break;

          case RepeatFrequency.dailyUntilPickup:
            var cursor = firstAt;
            int safety = 0;
            while (cursor.isBefore(cutoff) && safety < 14) {
              safety++;
              addCandidate(cursor, isMorningFinal: false);
              cursor = DateTime(
                cursor.year,
                cursor.month,
                cursor.day + 1,
                config.hour,
                config.minute,
              );
            }
            break;
        }

        // 2. Optional final morning-of-pickup reminder (before 7:00 AM)
        if (config.morningOfReminder && config.daysBefore > 0) {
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
    }

    // 3. Optional custom monthly reminder (next 6 upcoming occurrences)
    if (config.customMonthlyEnabled) {
      int customId = 9000;
      int addedMonthly = 0;
      for (int offset = 0; offset < 12 && addedMonthly < 6; offset++) {
        final targetMonthDate = DateTime(
          referenceNow.year,
          referenceNow.month + offset,
          1,
        );
        final lastDayOfMonth =
            DateTime(targetMonthDate.year, targetMonthDate.month + 1, 0).day;
        final clampedDay = config.customMonthlyDay.clamp(1, lastDayOfMonth);
        final fireAt = DateTime(
          targetMonthDate.year,
          targetMonthDate.month,
          clampedDay,
          config.customMonthlyHour,
          config.customMonthlyMinute,
        );
        if (!fireAt.isAfter(referenceNow)) continue;

        final label = config.customMonthlyLabel.trim().isEmpty
            ? 'Przypomnienie EkoTarnowo'
            : config.customMonthlyLabel.trim();

        planned.add(
          ScheduledReminderPreview(
            id: customId++,
            fireAt: fireAt,
            pickupDate: DateTime(fireAt.year, fireAt.month, fireAt.day),
            title: label,
            body:
                '$locationLabel · Comiesięczne przypomnienie ($clampedDay. dnia miesiąca).',
            fractions: const [],
            isMorningFinal: false,
          ),
        );
        addedMonthly++;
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
      // Cancel only scheduled reminders (IDs < 80000) so active TP-KOM
      // announcement notifications (IDs 80000+) stay visible in the tray.
      final pending = await _plugin.pendingNotificationRequests();
      for (final req in pending) {
        if (req.id < 80000) {
          await _plugin.cancel(id: req.id);
        }
      }
      if (!config.enabled && !config.customMonthlyEnabled) return planned;

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_ekotarnowo',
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
            icon: 'ic_stat_ekotarnowo',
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

  Future<void> showAnnouncementNotification(
    ScheduleAnnouncement announcement,
  ) async {
    await initialize();
    if (kIsWeb || !_initialized) return;
    try {
      final isUrgent = announcement.severity == 'urgent';
      final isWarn = announcement.severity == 'warning';
      final prefix = isUrgent
          ? 'Pilny komunikat TP-KOM'
          : isWarn
              ? 'Uwaga · TP-KOM'
              : 'Komunikat TP-KOM';
      final notifColor = isUrgent
          ? const Color(0xFFDC2626) // czerwony (pilne)
          : isWarn
              ? const Color(0xFFEAB308) // żółty (uwaga)
              : const Color(0xFF2563EB); // niebieski (info)
      final title = announcement.title.trim().isNotEmpty
          ? '$prefix: ${announcement.title.trim()}'
          : prefix;
      final body = announcement.body.trim();
      final notifId = 80000 + (announcement.id.hashCode.abs() % 10000);

      await _plugin.show(
        id: notifId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            announcementChannelId,
            announcementChannelName,
            channelDescription: announcementChannelDesc,
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            enableVibration: true,
            visibility: NotificationVisibility.public,
            color: notifColor,
            ticker: title,
            icon: 'ic_stat_ekotarnowo',
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (_) {
      // Safe no-op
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
            icon: 'ic_stat_ekotarnowo',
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
