import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/schedule_dataset.dart';
import '../models/waste_models.dart';
import 'home_widget_service.dart';
import 'notification_service.dart';
import 'push_messaging_service.dart';
import 'schedule_sync_service.dart';

class AppState extends ChangeNotifier {
  AppState({this.referenceNow, this.autoCheckUpdates = true});

  static const _kOnboardingDone = 'ekotarnowo_onboarding_done';
  static const _kLocationId = 'ekotarnowo_location_id';
  static const _kStreetName = 'ekotarnowo_street_name';
  static const _kNotifConfig = 'ekotarnowo_notif_config';
  static const _kWidgetConfig = 'ekotarnowo_widget_config';
  static const _kThemeMode = 'ekotarnowo_theme_mode';

  final DateTime? referenceNow;
  final bool autoCheckUpdates;
  DateTime get now => referenceNow ?? DateTime.now();

  bool _loaded = false;
  bool get loaded => _loaded;

  bool _onboardingCompleted = false;
  bool get onboardingCompleted => _onboardingCompleted;

  String _locationId = 'tp-a';
  String get locationId => _locationId;

  String? _streetName;
  String? get streetName => _streetName;

  NotificationConfig _notificationConfig = const NotificationConfig();
  NotificationConfig get notificationConfig => _notificationConfig;

  HomeWidgetConfig _widgetConfig = const HomeWidgetConfig();
  HomeWidgetConfig get widgetConfig => _widgetConfig;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  ScheduleDataset _dataset = TpKom2026Data.bundledDataset;
  ScheduleDataset get dataset => _dataset;

  bool _isRemoteDataset = false;
  bool get isRemoteDataset => _isRemoteDataset;

  String _remoteScheduleUrl = ScheduleSyncService.defaultRemoteUrl;
  String get remoteScheduleUrl => _remoteScheduleUrl;

  DateTime? _lastCheckedAt;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  bool _checkingUpdates = false;
  bool get checkingUpdates => _checkingUpdates;

  List<CollectionDay> _schedule = const [];
  List<CollectionDay> get schedule => _schedule;

  List<ScheduledReminderPreview> _plannedReminders = const [];
  List<ScheduledReminderPreview> get plannedReminders => _plannedReminders;

  WasteLocation get location => _dataset.findById(_locationId);

  List<ScheduleAnnouncement> get activeAnnouncements =>
      _dataset.activeAnnouncements(now, locationId: _locationId);

  bool get isDatasetOutdated => _dataset.year < now.year;

  String get displayAddress {
    if (_streetName != null && _streetName!.isNotEmpty) {
      return 'Tarnowo Podgórne – ul. $_streetName';
    }
    return location.shortName;
  }

  String get displayAddressFull {
    if (_streetName != null && _streetName!.isNotEmpty) {
      return 'Tarnowo Podgórne – ul. $_streetName (${location.shortName})';
    }
    return location.name;
  }

  List<CollectionDay> get upcomingDays {
    final today = DateTime(now.year, now.month, now.day);
    return _schedule.where((d) => !d.date.isBefore(today)).toList();
  }

  CollectionDay? get nextCollectionDay {
    final up = upcomingDays;
    if (up.isNotEmpty) return up.first;
    return _schedule.isNotEmpty ? _schedule.last : null;
  }

  CollectionDay? nextForFraction(WasteFraction fraction) {
    final today = DateTime(now.year, now.month, now.day);
    final matches = _schedule.where((d) => d.hasFraction(fraction)).toList();
    for (final m in matches) {
      if (!m.date.isBefore(today)) return m;
    }
    return null;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _onboardingCompleted = prefs.getBool(_kOnboardingDone) ?? false;
    _locationId = prefs.getString(_kLocationId) ?? 'tp-a';
    _streetName = prefs.getString(_kStreetName);
    _notificationConfig = NotificationConfig.decode(prefs.getString(_kNotifConfig));
    _widgetConfig = HomeWidgetConfig.decode(prefs.getString(_kWidgetConfig));

    final themeRaw = prefs.getString(_kThemeMode);
    _themeMode = switch (themeRaw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    _dataset = await ScheduleSyncService.instance.loadActiveDataset();
    _isRemoteDataset = await ScheduleSyncService.instance.isUsingRemoteDataset();
    _remoteScheduleUrl = await ScheduleSyncService.instance.getConfiguredUrl();
    _lastCheckedAt = await ScheduleSyncService.instance.getLastCheckedAt();

    // On fresh install (not yet on hosted JSON), fetch the latest schedule while
    // the animated splash screen is visible (up to 8s for Cloud Run cold start).
    if (autoCheckUpdates && _remoteScheduleUrl.isNotEmpty && !_isRemoteDataset) {
      try {
        await checkForScheduleUpdates(silent: true)
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        // Offline or slow network — continue with bundled fallback
      }
    }

    _rebuildSchedule();
    _loaded = true;
    notifyListeners();

    if (_onboardingCompleted) {
      await _syncBackgroundServices();
    }

    // On subsequent launches, refresh silently in the background immediately
    if (autoCheckUpdates && _remoteScheduleUrl.isNotEmpty && _isRemoteDataset) {
      checkForScheduleUpdates(silent: true);
    }
  }

  /// Called when the app returns to foreground so new admin announcements
  /// appear immediately without waiting for the periodic background task.
  Future<void> onAppResumed() async {
    if (!autoCheckUpdates || _checkingUpdates || _remoteScheduleUrl.isEmpty) {
      return;
    }
    final last = _lastCheckedAt;
    if (last != null && DateTime.now().difference(last).inSeconds < 5) {
      return;
    }
    await checkForScheduleUpdates(silent: true);
  }

  void _rebuildSchedule() {
    _schedule = _dataset.buildSchedule(location);
    _plannedReminders = NotificationService.computePlannedReminders(
      schedule: _schedule,
      config: _notificationConfig,
      locationLabel: displayAddress,
      now: now,
    );
  }

  Future<ScheduleSyncResult> checkForScheduleUpdates({
    http.Client? client,
    String? urlOverride,
    bool forceApply = false,
    bool silent = false,
  }) async {
    if (!silent) {
      _checkingUpdates = true;
      notifyListeners();
    }
    try {
      final result = await ScheduleSyncService.instance.checkForUpdates(
        client: client,
        urlOverride: urlOverride,
        forceApply: forceApply,
      );
      _lastCheckedAt = await ScheduleSyncService.instance.getLastCheckedAt();
      _isRemoteDataset = await ScheduleSyncService.instance.isUsingRemoteDataset();
      if (result.status == ScheduleSyncStatus.updated ||
          result.status == ScheduleSyncStatus.upToDate) {
        _dataset = result.dataset;
        _rebuildSchedule();
        if (_onboardingCompleted) {
          await _syncBackgroundServices();
          for (final announcement in result.newAnnouncements) {
            if (announcement.appliesToLocation(_locationId)) {
              await NotificationService.instance
                  .showAnnouncementNotification(announcement);
            }
          }
        }
      }
      return result;
    } finally {
      _checkingUpdates = false;
      notifyListeners();
    }
  }

  Future<void> setRemoteScheduleUrl(String url) async {
    await ScheduleSyncService.instance.setCustomUrl(url);
    _remoteScheduleUrl = await ScheduleSyncService.instance.getConfiguredUrl();
    notifyListeners();
  }

  Future<void> resetToBundledSchedule() async {
    await ScheduleSyncService.instance.clearCachedRemoteDataset();
    _dataset = TpKom2026Data.bundledDataset;
    _isRemoteDataset = false;
    _rebuildSchedule();
    notifyListeners();
    await _syncBackgroundServices();
  }

  Future<void> completeOnboarding({
    required String locationId,
    String? streetName,
    required NotificationConfig notificationConfig,
  }) async {
    _locationId = locationId;
    _streetName = streetName;
    _notificationConfig = notificationConfig;
    _onboardingCompleted = true;
    _rebuildSchedule();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingDone, true);
    await prefs.setString(_kLocationId, _locationId);
    if (_streetName != null) {
      await prefs.setString(_kStreetName, _streetName!);
    } else {
      await prefs.remove(_kStreetName);
    }
    await prefs.setString(_kNotifConfig, _notificationConfig.encode());

    if (_notificationConfig.enabled) {
      await NotificationService.instance.requestPermissions();
    }
    await _syncBackgroundServices();
    if (autoCheckUpdates && !_isRemoteDataset && _remoteScheduleUrl.isNotEmpty) {
      checkForScheduleUpdates(silent: true);
    }
  }

  Future<void> setLocation(String locationId, {String? streetName}) async {
    _locationId = locationId;
    _streetName = streetName;
    _rebuildSchedule();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocationId, _locationId);
    if (_streetName != null) {
      await prefs.setString(_kStreetName, _streetName!);
    } else {
      await prefs.remove(_kStreetName);
    }
    await _syncBackgroundServices();
  }

  Future<void> updateNotificationConfig(NotificationConfig config) async {
    _notificationConfig = config;
    _rebuildSchedule();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kNotifConfig, _notificationConfig.encode());
    if (_notificationConfig.enabled || _notificationConfig.customMonthlyEnabled) {
      await NotificationService.instance.requestPermissions();
    }
    await _syncBackgroundServices();
  }

  Future<void> updateWidgetConfig(HomeWidgetConfig config) async {
    _widgetConfig = config;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWidgetConfig, _widgetConfig.encode());
    await HomeWidgetService.instance.syncWidget(
      locationLabel: displayAddress,
      schedule: _schedule,
      config: _widgetConfig,
      now: now,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, mode.name);
  }

  Future<void> resetOnboarding() async {
    _onboardingCompleted = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingDone, false);
  }

  Future<bool> triggerTestNotification() {
    return NotificationService.instance.showTestNotification(
      locationLabel: displayAddress,
      nextDay: nextCollectionDay,
    );
  }

  Future<void> _syncBackgroundServices() async {
    _plannedReminders = await NotificationService.instance.syncSchedule(
      schedule: _schedule,
      config: _notificationConfig,
      locationLabel: displayAddress,
      now: now,
    );
    await HomeWidgetService.instance.syncWidget(
      locationLabel: displayAddress,
      schedule: _schedule,
      config: _widgetConfig,
      now: now,
    );
    await PushMessagingService.instance.syncLocationTopic(_locationId);
    notifyListeners();
  }
}
