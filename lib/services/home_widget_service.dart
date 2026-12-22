import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';

class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  static const String androidWidgetName = 'EkoTarnowoWidgetProvider';
  static const String iOSWidgetName = 'EkoTarnowoWidget';
  static const String appGroupId = 'group.pl.tarnowopodgorne.ekotarnowo';

  Future<void> syncWidget({
    required String locationLabel,
    required List<CollectionDay> schedule,
    required HomeWidgetConfig config,
    DateTime? now,
  }) async {
    if (kIsWeb) return;

    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final upcoming = schedule.where((d) => !d.date.isBefore(today)).toList();
    final list = upcoming.isNotEmpty
        ? upcoming
        : (schedule.isNotEmpty ? [schedule.last] : <CollectionDay>[]);

    final first = list.isNotEmpty ? list[0] : null;
    final second = !config.compactSize && list.length > 1 ? list[1] : null;
    final third = !config.compactSize && list.length > 2 ? list[2] : null;

    final countdown = first != null && config.showCountdown && !first.date.isBefore(today)
        ? TpKom2026Data.formatRelativeDays(
            TpKom2026Data.dayDifference(today, first.date),
          )
        : '';

    try {
      await HomeWidget.setAppGroupId(appGroupId);
      await HomeWidget.saveWidgetData<String>('location_title', locationLabel);
      await HomeWidget.saveWidgetData<bool>('compact_mode', config.compactSize);
      await HomeWidget.saveWidgetData<String>(
        'next_title',
        first?.summaryLabel() ?? 'Brak kolejnych terminów',
      );
      await HomeWidget.saveWidgetData<String>(
        'next_date',
        first != null
            ? TpKom2026Data.formatPolishDate(first.date, withYear: false)
            : '',
      );
      await HomeWidget.saveWidgetData<String>('next_countdown', countdown);
      await HomeWidget.saveWidgetData<String>(
        'second_line',
        second != null
            ? '${TpKom2026Data.formatShortDate(second.date)} · ${second.summaryLabel()}'
            : '',
      );
      await HomeWidget.saveWidgetData<String>(
        'third_line',
        third != null
            ? '${TpKom2026Data.formatShortDate(third.date)} · ${third.summaryLabel()}'
            : '',
      );
      await HomeWidget.updateWidget(
        name: androidWidgetName,
        androidName: androidWidgetName,
        iOSName: iOSWidgetName,
      );
    } catch (_) {
      // Safe no-op in tests or unsupported platforms
    }
  }

  Future<bool> requestPinToHomeScreen() async {
    if (kIsWeb) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (!supported) return false;
      await HomeWidget.requestPinWidget(
        name: androidWidgetName,
        androidName: androidWidgetName,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
