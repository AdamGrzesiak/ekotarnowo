import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tpkom_2026_data.dart';
import '../models/schedule_dataset.dart';

enum ScheduleSyncStatus {
  updated,
  upToDate,
  notConfigured,
  error,
}

class ScheduleSyncResult {
  const ScheduleSyncResult({
    required this.status,
    required this.dataset,
    this.message,
    this.checkedAt,
    this.newAnnouncements = const [],
    this.wasInitialRemoteSync = false,
  });

  final ScheduleSyncStatus status;
  final ScheduleDataset dataset;
  final String? message;
  final DateTime? checkedAt;
  final List<ScheduleAnnouncement> newAnnouncements;
  final bool wasInitialRemoteSync;
}

/// Manages over-the-air (OTA) schedule updates from a hosted `schedule.json` URL,
/// while keeping the bundled 2026 schedule as a guaranteed offline fallback.
class ScheduleSyncService {
  ScheduleSyncService._();
  static final ScheduleSyncService instance = ScheduleSyncService._();

  /// Live Google Cloud Run HTTPS endpoint serving the OTA `schedule.json`
  /// (can also be overridden in app settings).
  static const String defaultRemoteUrl =
      'https://ekotarnowo.cloud.run/schedule.json';

  static const _kCachedScheduleJson = 'ekotarnowo_cached_schedule_json';
  static const _kCustomScheduleUrl = 'ekotarnowo_custom_schedule_url';
  static const _kLastCheckedIso = 'ekotarnowo_schedule_last_checked';
  static const _kIsRemoteSource = 'ekotarnowo_schedule_is_remote';
  static const _kSeenAnnouncementIds = 'ekotarnowo_seen_announcement_ids';
  static const _kLastNotifiedScheduleVersion =
      'ekotarnowo_last_notified_schedule_version';

  Future<String> getConfiguredUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final custom = prefs.getString(_kCustomScheduleUrl)?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    return defaultRemoteUrl;
  }

  Future<void> setCustomUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url.trim();
    if (clean.isEmpty) {
      await prefs.remove(_kCustomScheduleUrl);
    } else {
      await prefs.setString(_kCustomScheduleUrl, clean);
    }
  }

  Future<DateTime?> getLastCheckedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final iso = prefs.getString(_kLastCheckedIso);
    return iso == null ? null : DateTime.tryParse(iso);
  }

  Future<bool> isUsingRemoteDataset() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kIsRemoteSource) ?? false;
  }

  Future<String?> getLastNotifiedVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastNotifiedScheduleVersion);
  }

  Future<void> markVersionNotified(String version) async {
    if (version.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastNotifiedScheduleVersion, version);
  }

  /// Loads the newest available dataset between the bundled data and cached OTA JSON.
  Future<ScheduleDataset> loadActiveDataset() async {
    final bundled = TpKom2026Data.bundledDataset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final cachedRaw = prefs.getString(_kCachedScheduleJson);
    if (cachedRaw == null || cachedRaw.isEmpty) {
      return bundled;
    }
    try {
      final cached = ScheduleDataset.decode(cachedRaw);
      if (ScheduleDataset.compareVersions(cached.version, bundled.version) >= 0) {
        return cached;
      }
      // Bundled app data is newer than cached JSON -> clear stale cache
      await prefs.remove(_kCachedScheduleJson);
      await prefs.setBool(_kIsRemoteSource, false);
      return bundled;
    } catch (_) {
      return bundled;
    }
  }

  Future<void> clearCachedRemoteDataset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kCachedScheduleJson);
    await prefs.setBool(_kIsRemoteSource, false);
  }

  Future<void> markAnnouncementSeen(String id) async {
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final seen = (prefs.getStringList(_kSeenAnnouncementIds) ?? const []).toSet();
    if (seen.add(id)) {
      final list = seen.toList();
      final trimmed = list.length > 100 ? list.sublist(list.length - 100) : list;
      await prefs.setStringList(_kSeenAnnouncementIds, trimmed);
    }
  }

  Future<List<ScheduleAnnouncement>> _detectAndRecordNewAnnouncements({
    required SharedPreferences prefs,
    required ScheduleDataset previous,
    required ScheduleDataset remote,
    required DateTime now,
  }) async {
    final storedSeen = prefs.getStringList(_kSeenAnnouncementIds);
    final seenIds = storedSeen != null
        ? storedSeen.toSet()
        : previous.announcements
            .map((a) => a.id)
            .where((id) => id.isNotEmpty)
            .toSet();

    final activeRemote = remote.activeAnnouncements(now);
    final newlyAdded = <ScheduleAnnouncement>[];
    for (final announcement in activeRemote) {
      final key = announcement.id.isNotEmpty
          ? announcement.id
          : '${announcement.title}|${announcement.body}';
      if (!seenIds.contains(key)) {
        newlyAdded.add(announcement);
        seenIds.add(key);
      }
    }

    if (storedSeen == null || newlyAdded.isNotEmpty) {
      // Keep the stored list bounded to the most recent 100 IDs
      final list = seenIds.toList();
      final trimmed = list.length > 100 ? list.sublist(list.length - 100) : list;
      await prefs.setStringList(_kSeenAnnouncementIds, trimmed);
    }

    return newlyAdded;
  }

  /// Downloads and validates `schedule.json` from [urlOverride] or configured URL.
  Future<ScheduleSyncResult> checkForUpdates({
    http.Client? client,
    String? urlOverride,
    bool forceApply = false,
  }) async {
    final current = await loadActiveDataset();
    final url = (urlOverride ?? await getConfiguredUrl()).trim();
    if (url.isEmpty) {
      return ScheduleSyncResult(
        status: ScheduleSyncStatus.notConfigured,
        dataset: current,
        message: 'Nie skonfigurowano jeszcze adresu URL zdalnego pliku schedule.json.',
      );
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || (!uri.isScheme('https') && !uri.isScheme('http'))) {
      return ScheduleSyncResult(
        status: ScheduleSyncStatus.error,
        dataset: current,
        message: 'Nieprawidłowy adres URL: $url',
      );
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final response = await httpClient.get(
        uri,
        headers: const {
          'Accept': 'application/json',
          'Cache-Control': 'no-cache',
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        return ScheduleSyncResult(
          status: ScheduleSyncStatus.error,
          dataset: current,
          message: 'Serwer zwrócił kod HTTP ${response.statusCode}.',
        );
      }

      final remote = ScheduleDataset.decode(response.body);
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLastCheckedIso, now.toIso8601String());

      final newAnnouncements = await _detectAndRecordNewAnnouncements(
        prefs: prefs,
        previous: current,
        remote: remote,
        now: now,
      );

      final wasRemote = prefs.getBool(_kIsRemoteSource) ?? false;
      final isNewer = remote.isNewerThan(current.version);
      final hasDifferentContent = remote.encode() != current.encode();

      if (isNewer || (forceApply && hasDifferentContent)) {
        await prefs.setString(_kCachedScheduleJson, remote.encode());
        await prefs.setBool(_kIsRemoteSource, true);
        return ScheduleSyncResult(
          status: ScheduleSyncStatus.updated,
          dataset: remote,
          checkedAt: now,
          newAnnouncements: newAnnouncements,
          wasInitialRemoteSync: !wasRemote,
          message: 'Zaktualizowano harmonogram do wersji ${remote.version} (rok ${remote.year}).',
        );
      }

      // Even if version matches bundled data, switch source to hosted JSON
      if (!wasRemote || hasDifferentContent) {
        await prefs.setString(_kCachedScheduleJson, remote.encode());
        await prefs.setBool(_kIsRemoteSource, true);
      }

      return ScheduleSyncResult(
        status: ScheduleSyncStatus.upToDate,
        dataset: remote,
        checkedAt: now,
        newAnnouncements: newAnnouncements,
        message: 'Harmonogram jest aktualny (wersja ${remote.version}).',
      );
    } catch (e) {
      return ScheduleSyncResult(
        status: ScheduleSyncStatus.error,
        dataset: current,
        message: 'Nie udało się pobrać aktualizacji (sprawdź połączenie z internetem).',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }
}
