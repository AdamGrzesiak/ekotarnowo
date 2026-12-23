import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ekotarnowo/data/tpkom_2026_data.dart';
import 'package:ekotarnowo/main.dart';
import 'package:ekotarnowo/models/notification_config.dart';
import 'package:ekotarnowo/models/schedule_dataset.dart';
import 'package:ekotarnowo/models/waste_models.dart';
import 'package:ekotarnowo/services/app_state.dart';
import 'package:ekotarnowo/services/notification_service.dart';
import 'package:ekotarnowo/services/schedule_sync_service.dart';

void main() {
  group('TpKom2026Data integrity', () {
    test('contains all 25 zones and 107 Tarnowo Podgórne streets', () {
      expect(TpKom2026Data.locations.length, 25);
      final streetEntries =
          TpKom2026Data.searchIndex.where((e) => e.isStreet).toList();
      expect(streetEntries.length, 107);
    });

    test('resolves mixed-row street Makowa to tp-b (T1_7 + T2_7)', () {
      final matches = TpKom2026Data.search('Makowa');
      expect(matches, isNotEmpty);
      expect(matches.first.streetName, 'Makowa');
      expect(matches.first.locationId, 'tp-b');

      final loc = TpKom2026Data.findById('tp-b');
      final schedule = TpKom2026Data.buildSchedule(loc);
      // Jan 2026 for T1_7 has mixed on 13, 27; T2_7 has seg on 7, 20 (20 = BIO)
      final jan13 = schedule.firstWhere((d) => d.date == DateTime(2026, 1, 13));
      final jan20 = schedule.firstWhere((d) => d.date == DateTime(2026, 1, 20));
      final feb3 = schedule.firstWhere((d) => d.date == DateTime(2026, 2, 3));
      expect(jan13.hasFraction(WasteFraction.mixed), isTrue);
      expect(jan20.hasFraction(WasteFraction.segregated), isTrue);
      expect(jan20.hasFraction(WasteFraction.bio), isTrue);
      expect(feb3.hasFraction(WasteFraction.trees), isTrue);
    });

    test('Polish diacritic-insensitive search finds Przeźmierowo and Różana', () {
      expect(
        TpKom2026Data.search('przezmierowo').any((e) => e.locationId == 'przezmierowo-wsch'),
        isTrue,
      );
      expect(
        TpKom2026Data.search('rozana').first.streetName,
        'Różana',
      );
    });
  });

  group('NotificationService scheduler', () {
    test('schedules lead time, hourly repeats with quiet hours, and morning-of final alert', () {
      final loc = TpKom2026Data.findById('chyby');
      final schedule = TpKom2026Data.buildSchedule(loc);
      // Chyby first pickup in Jan 2026 is Jan 5 (mixed + seg)
      const config = NotificationConfig(
        enabled: true,
        daysBefore: 1,
        hour: 18,
        minute: 0,
        repeatFrequency: RepeatFrequency.every2Hours,
        maxRepeats: 3,
        morningOfReminder: true,
        morningHour: 6,
        morningMinute: 15,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 6,
      );

      final reminders = NotificationService.computePlannedReminders(
        schedule: schedule,
        config: config,
        locationLabel: 'Chyby',
        now: DateTime(2026, 1, 1, 10, 0),
        maxTotal: 10,
      );

      final jan5Reminders =
          reminders.where((r) => r.pickupDate == DateTime(2026, 1, 5)).toList();
      // Expected: Jan 4 18:00, Jan 4 20:00 (22:00 skipped by quiet hours, 00:00..04:00 skipped, 06:00 fires!), plus Jan 5 06:15 morning final!
      expect(jan5Reminders.length, 4);
      expect(jan5Reminders[0].fireAt, DateTime(2026, 1, 4, 18, 0));
      expect(jan5Reminders[1].fireAt, DateTime(2026, 1, 4, 20, 0));
      expect(jan5Reminders[2].fireAt, DateTime(2026, 1, 5, 6, 0));
      expect(jan5Reminders[3].fireAt, DateTime(2026, 1, 5, 6, 15));
      expect(jan5Reminders[3].isMorningFinal, isTrue);
    });

    test('schedules dailyUntilPickup from 3 days before', () {
      final loc = TpKom2026Data.findById('chyby');
      final schedule = TpKom2026Data.buildSchedule(loc);
      const config = NotificationConfig(
        enabled: true,
        daysBefore: 3,
        hour: 19,
        minute: 30,
        repeatFrequency: RepeatFrequency.dailyUntilPickup,
        morningOfReminder: false,
      );

      final reminders = NotificationService.computePlannedReminders(
        schedule: schedule,
        config: config,
        locationLabel: 'Chyby',
        now: DateTime(2026, 1, 1, 8, 0),
        maxTotal: 10,
      );

      final jan5 =
          reminders.where((r) => r.pickupDate == DateTime(2026, 1, 5)).toList();
      expect(jan5.map((e) => e.fireAt).toList(), [
        DateTime(2026, 1, 2, 19, 30),
        DateTime(2026, 1, 3, 19, 30),
        DateTime(2026, 1, 4, 19, 30),
      ]);
    });
  });

  group('Onboarding & App Flow widget test', () {
    testWidgets('completes one-time onboarding and opens EkoTarnowo dashboard', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final appState = AppState(referenceNow: DateTime(2026, 1, 10, 12, 0));
      await appState.load();

      await tester.pumpWidget(EkoTarnowoApp(appState: appState));
      await tester.pumpAndSettle();

      // Step 1: Welcome
      expect(find.text('EkoTarnowo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding_start_btn')));
      await tester.pumpAndSettle();

      // Step 2: Select locality
      expect(find.text('Gdzie mieszkasz?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Lusowo');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Lusowo'),
        ).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding_location_next_btn')));
      await tester.pumpAndSettle();

      // Step 3: Notifications -> Finish
      expect(find.text('Przypomnienia o wywozie'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding_finish_btn')));
      await tester.pumpAndSettle();

      // Main app shell loaded with Lusowo
      expect(appState.onboardingCompleted, isTrue);
      expect(appState.locationId, 'lusowo');
      expect(find.text('Kalendarz'), findsOneWidget);
      expect(find.text('Alerty'), findsOneWidget);

      // Navigate to Notifications tab and verify simplified controls
      await tester.tap(find.text('Alerty'));
      await tester.pumpAndSettle();
      expect(find.text('Kiedy przypomnieć?'), findsOneWidget);
      expect(find.text('Częstotliwość'), findsOneWidget);
      expect(find.text('Symulacja'), findsNothing);

      // Navigate to More tab and verify Home Screen Widget studio & schedule check button
      await tester.tap(find.text('Więcej'));
      await tester.pumpAndSettle();
      expect(find.text('Widget na ekran główny'), findsOneWidget);
      expect(find.text('Dodaj widget na ekran główny'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sprawdź, czy aktualny'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Sprawdź, czy aktualny'), findsOneWidget);
    });
  });

  group('OTA ScheduleSyncService', () {
    test('downloads newer 2027.1 schedule.json with announcement and updates AppState', () async {
      SharedPreferences.setMockInitialValues({
        'ekotarnowo_onboarding_done': true,
        'ekotarnowo_location_id': 'chyby',
      });

      final remoteJson = TpKom2026Data.bundledDataset.toJson();
      remoteJson['version'] = '2027.1';
      remoteJson['year'] = 2027;
      remoteJson['announcements'] = [
        {
          'id': 'holiday-2027',
          'title': 'Zmiana świąteczna TP-KOM',
          'body': 'Odbiór z 1 stycznia przeniesiony na 2 stycznia.',
          'severity': 'warning',
          'expiresAt': '2027-01-10',
        },
      ];

      final mockClient = MockClient((request) async {
        expect(request.url.toString(), 'https://example.web.app/schedule.json');
        return http.Response(
          jsonEncode(remoteJson),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final appState = AppState(
        referenceNow: DateTime(2027, 1, 1, 9, 0),
        autoCheckUpdates: false,
      );
      await appState.load();
      expect(appState.dataset.version, '2026.1');

      await appState.setRemoteScheduleUrl('https://example.web.app/schedule.json');
      final res = await appState.checkForScheduleUpdates(client: mockClient);

      expect(res.status, ScheduleSyncStatus.updated);
      expect(res.newAnnouncements.length, 1);
      expect(res.newAnnouncements.first.id, 'holiday-2027');
      expect(appState.dataset.version, '2027.1');
      expect(appState.dataset.year, 2027);
      expect(appState.isRemoteDataset, isTrue);
      expect(appState.activeAnnouncements.length, 1);
      expect(appState.activeAnnouncements.first.title, 'Zmiana świąteczna TP-KOM');

      // Second check with same announcement should not report it as new again
      final res2 = await appState.checkForScheduleUpdates(client: mockClient);
      expect(res2.status, ScheduleSyncStatus.upToDate);
      expect(res2.newAnnouncements, isEmpty);

      // Reloading AppState from SharedPreferences keeps cached 2027.1 schedule
      final reloaded = AppState(
        referenceNow: DateTime(2027, 1, 1, 9, 0),
        autoCheckUpdates: false,
      );
      await reloaded.load();
      expect(reloaded.dataset.version, '2027.1');
      expect(reloaded.isRemoteDataset, isTrue);
    });

    test('hosting/schedule.json exists and decodes cleanly', () {
      final file = File('hosting/schedule.json');
      expect(file.existsSync(), isTrue);
      final ds = ScheduleDataset.decode(file.readAsStringSync());
      expect(ds.version, '2026.1');
      expect(ds.locations.length, 25);
    });
  });
}
