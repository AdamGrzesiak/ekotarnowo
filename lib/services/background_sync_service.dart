import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../models/notification_config.dart';
import 'home_widget_service.dart';
import 'notification_service.dart';
import 'schedule_sync_service.dart';

const String kBackgroundSyncUniqueName = 'ekotarnowo_periodic_sync';
const String kBackgroundSyncTaskName = 'ekotarnowo_daily_sync_task';

/// Top-level Workmanager entry point executed in the background on Android/iOS.
/// Refreshes remote `schedule.json`, updates Home Screen Widget countdowns,
/// and tops up the scheduled local notifications window.
@pragma('vm:entry-point')
void ekoTarnowoCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await NotificationService.instance.initialize();

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final onboardingDone = prefs.getBool('ekotarnowo_onboarding_done') ?? false;
      if (!onboardingDone) return true;

      // 1. Check for remote OTA schedule.json update
      final syncRes = await ScheduleSyncService.instance.checkForUpdates();
      final dataset = syncRes.dataset;

      // 2. Load user preferences
      final locId = prefs.getString('ekotarnowo_location_id') ?? 'tp-a';
      final street = prefs.getString('ekotarnowo_street_name');
      final notifConfig = NotificationConfig.decode(
        prefs.getString('ekotarnowo_notif_config'),
      );
      final widgetConfig = HomeWidgetConfig.decode(
        prefs.getString('ekotarnowo_widget_config'),
      );

      final location = dataset.findById(locId);
      final label = (street != null && street.isNotEmpty)
          ? 'Tarnowo Podgórne – ul. $street'
          : location.shortName;
      final schedule = dataset.buildSchedule(location);

      // 3. Re-sync OS notifications & Home Screen Widget
      await NotificationService.instance.syncSchedule(
        schedule: schedule,
        config: notifConfig,
        locationLabel: label,
      );
      await HomeWidgetService.instance.syncWidget(
        locationLabel: label,
        schedule: schedule,
        config: widgetConfig,
      );

      // 4. Notify user immediately about new TP-KOM announcements or real schedule update
      final relevantAnnouncements = syncRes.newAnnouncements
          .where((a) => a.appliesToLocation(locId))
          .toList();
      if (relevantAnnouncements.isNotEmpty) {
        for (final announcement in relevantAnnouncements) {
          await NotificationService.instance
              .showAnnouncementNotification(announcement);
        }
      } else if (syncRes.status == ScheduleSyncStatus.updated) {
        final lastNotified =
            await ScheduleSyncService.instance.getLastNotifiedVersion();
        if (syncRes.wasInitialRemoteSync) {
          await ScheduleSyncService.instance.markVersionNotified(dataset.version);
        } else if (notifConfig.enabled && lastNotified != dataset.version) {
          await ScheduleSyncService.instance.markVersionNotified(dataset.version);
          await NotificationService.instance.showScheduleUpdatedNotification(
            version: dataset.version,
            year: dataset.year,
          );
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

class BackgroundSyncService {
  BackgroundSyncService._();
  static final BackgroundSyncService instance = BackgroundSyncService._();

  bool _registered = false;

  Future<void> initializeAndRegister() async {
    if (kIsWeb || _registered) return;
    try {
      await Workmanager().initialize(ekoTarnowoCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        kBackgroundSyncUniqueName,
        kBackgroundSyncTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        constraints: Constraints(networkType: NetworkType.connected),
      );
      _registered = true;
    } catch (_) {
      // Safe no-op in unit tests or unsupported desktop hosts
    }
  }
}
