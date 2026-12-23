import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../models/schedule_dataset.dart';
import 'notification_service.dart';
import 'schedule_sync_service.dart';

/// Topic subscribed by all EkoTarnowo devices — zero personal data or accounts.
const String kAnnouncementsTopic = 'tpkom_announcements';

@pragma('vm:entry-point')
Future<void> ekoTarnowoFcmBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    final annId = message.data['announcementId']?.toString() ?? '';
    if (annId.isNotEmpty) {
      await ScheduleSyncService.instance.markAnnouncementSeen(annId);
    }
  } catch (_) {
    // Safe no-op in background isolate
  }
}

class PushMessagingService {
  PushMessagingService._();
  static final PushMessagingService instance = PushMessagingService._();

  bool _initialized = false;

  Future<void> initialize({
    required Future<void> Function() onAnnouncementReceived,
  }) async {
    if (kIsWeb || _initialized) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(ekoTarnowoFcmBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic(kAnnouncementsTopic);

      // Foreground push: show heads-up notification immediately & refresh schedule
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final annId = message.data['announcementId']?.toString() ??
            'fcm-${DateTime.now().millisecondsSinceEpoch}';
        final title = message.data['title']?.toString() ??
            message.notification?.title ??
            'Komunikat TP-KOM';
        final body = message.data['body']?.toString() ??
            message.notification?.body ??
            '';
        final severity = message.data['severity']?.toString() ?? 'info';

        await ScheduleSyncService.instance.markAnnouncementSeen(annId);
        if (body.isNotEmpty) {
          await NotificationService.instance.showAnnouncementNotification(
            ScheduleAnnouncement(
              id: annId,
              title: title,
              body: body,
              severity: severity,
            ),
          );
        }
        await onAnnouncementReceived();
      });

      // User tapped a background push notification -> refresh immediately
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
        final annId = message.data['announcementId']?.toString() ?? '';
        if (annId.isNotEmpty) {
          await ScheduleSyncService.instance.markAnnouncementSeen(annId);
        }
        await onAnnouncementReceived();
      });

      _initialized = true;
    } catch (_) {
      // Safe no-op in unit tests or unsupported desktop hosts
    }
  }
}
