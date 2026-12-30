import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule_dataset.dart';
import 'notification_service.dart';
import 'schedule_sync_service.dart';

/// Topic subscribed by all EkoTarnowo devices — zero personal data or accounts.
const String kAnnouncementsTopic = 'tpkom_announcements';
const String kLocationTopicPrefix = 'tpkom_loc_';
const String _kSubscribedLocationTopicKey = 'ekotarnowo_subscribed_loc_topic';

String locationTopicName(String locationId) {
  final sanitized = locationId.replaceAll(RegExp(r'[^a-zA-Z0-9\-_.~%]'), '_');
  return '$kLocationTopicPrefix$sanitized';
}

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

      // Ensure currently selected location topic is subscribed on launch
      final prefs = await SharedPreferences.getInstance();
      final savedLocId = prefs.getString('ekotarnowo_location_id');
      if (savedLocId != null && savedLocId.isNotEmpty) {
        await syncLocationTopic(savedLocId);
      }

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
        final rawTargets = message.data['targetLocationIds']?.toString() ?? '';
        final targetIds = rawTargets
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();

        final currentPrefs = await SharedPreferences.getInstance();
        final currentLoc = currentPrefs.getString('ekotarnowo_location_id') ?? 'tp-a';
        final ann = ScheduleAnnouncement(
          id: annId,
          title: title,
          body: body,
          severity: severity,
          targetLocationIds: targetIds,
        );

        await ScheduleSyncService.instance.markAnnouncementSeen(annId);
        if (body.isNotEmpty && ann.appliesToLocation(currentLoc)) {
          await NotificationService.instance.showAnnouncementNotification(ann);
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

  /// Subscribes the device to the selected location's FCM topic and unsubscribes
  /// from any previously subscribed location topic.
  Future<void> syncLocationTopic(String locationId) async {
    if (kIsWeb || locationId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final nextTopic = locationTopicName(locationId);
      final prevTopic = prefs.getString(_kSubscribedLocationTopicKey);
      if (prevTopic == nextTopic) return;

      final messaging = FirebaseMessaging.instance;
      if (prevTopic != null && prevTopic.isNotEmpty) {
        await messaging.unsubscribeFromTopic(prevTopic);
      }
      await messaging.subscribeToTopic(nextTopic);
      await prefs.setString(_kSubscribedLocationTopicKey, nextTopic);
    } catch (_) {
      // Safe no-op in unit tests or when Firebase is not initialized
    }
  }
}
