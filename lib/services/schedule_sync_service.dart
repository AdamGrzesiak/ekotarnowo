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
  });

  final ScheduleSyncStatus status;
  final ScheduleDataset dataset;
  final String? message;
  final DateTime? checkedAt;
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

  /// Loads the newest available dataset between the bundled data and cached OTA JSON.
  Future<ScheduleDataset> loadActiveDataset() async {
    final bundled = TpKom2026Data.bundledDataset;
    final prefs = await SharedPreferences.getInstance();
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
        headers: const {'Accept': 'application/json'},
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
