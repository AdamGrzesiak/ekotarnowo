import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';
import '../services/app_state.dart';
import '../services/notification_service.dart';
import '../widgets/fraction_badge.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _previewSampleJan = false;

  Future<void> _update(NotificationConfig next) async {
    await widget.appState.updateNotificationConfig(next);
  }

  Future<void> _pickPrimaryTime(NotificationConfig cfg) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cfg.hour, minute: cfg.minute),
      helpText: 'Godzina pierwszego przypomnienia',
    );
    if (picked != null) {
      await _update(cfg.copyWith(hour: picked.hour, minute: picked.minute));
    }
  }

  Future<void> _pickMorningTime(NotificationConfig cfg) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cfg.morningHour, minute: cfg.morningMinute),
      helpText: 'Godzina porannego przypomnienia (przed 7:00)',
    );
    if (picked != null) {
      await _update(
        cfg.copyWith(morningHour: picked.hour, morningMinute: picked.minute),
      );
    }
  }

  Future<void> _sendTest() async {
    final ok = await widget.appState.triggerTestNotification();
    if (!mounted) return;
    final nextDay = widget.appState.nextCollectionDay;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          ok
              ? 'Wysłano testowe powiadomienie${nextDay != null ? " (${nextDay.summaryLabel()})" : ""}.'
              : 'Sprawdź uprawnienia powiadomień w ustawieniach telefonu.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cfg = widget.appState.notificationConfig;

    final liveReminders = widget.appState.plannedReminders;
    final sampleReminders = NotificationService.computePlannedReminders(
      schedule: widget.appState.schedule,
      config: cfg,
      locationLabel: widget.appState.displayAddress,
      now: DateTime(2026, 1, 1, 8, 0),
      maxTotal: 8,
    );
    final shownReminders =
        (_previewSampleJan || liveReminders.isEmpty) ? sampleReminders : liveReminders.take(8).toList();
    final isShowingSample = _previewSampleJan || liveReminders.isEmpty;

    final isHourlyRepeat = cfg.repeatFrequency == RepeatFrequency.every2Hours ||
        cfg.repeatFrequency == RepeatFrequency.every3Hours ||
        cfg.repeatFrequency == RepeatFrequency.every6Hours;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Powiadomienia'),
        actions: [
          TextButton.icon(
            onPressed: _sendTest,
            icon: const Icon(Icons.send_rounded, size: 17),
            label: const Text('Test'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // Master toggle card
          Card(
            child: SwitchListTile(
              value: cfg.enabled,
              onChanged: (v) => _update(cfg.copyWith(enabled: v)),
              title: const Text(
                'Przypomnienia o odbiorach',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              subtitle: Text(
                cfg.enabled
                    ? '${cfg.leadLabel} o ${cfg.formattedTime} · ${cfg.repeatFrequency.label}'
                    : 'Powiadomienia są obecnie wyłączone',
              ),
              secondary: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  cfg.enabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_rounded,
                  color: scheme.primary,
                ),
              ),
            ),
          ),

          if (cfg.enabled) ...[
            const SizedBox(height: 16),

            // 1. Lead time & hour ("Jak wcześnie")
            const _SectionTitle(
              icon: Icons.schedule_rounded,
              title: 'Jak wcześnie przypomnieć?',
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [0, 1, 2, 3, 7].map((days) {
                        final label = switch (days) {
                          0 => 'W dniu odbioru',
                          1 => '1 dzień przed',
                          2 => '2 dni przed',
                          3 => '3 dni przed',
                          _ => 'Tydzień przed',
                        };
                        return ChoiceChip(
                          label: Text(label),
                          selected: cfg.daysBefore == days,
                          onSelected: (_) =>
                              _update(cfg.copyWith(daysBefore: days)),
                        );
                      }).toList(),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Godzina pierwszego alertu',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Najwygodniej wieczorem (np. 19:00) przed wystawieniem kosza.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.tonalIcon(
                          onPressed: () => _pickPrimaryTime(cfg),
                          icon: const Icon(Icons.access_time_rounded, size: 18),
                          label: Text(
                            cfg.formattedTime,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 2. Repeat frequency ("Jak często")
            const _SectionTitle(
              icon: Icons.repeat_rounded,
              title: 'Jak często ponawiać przypomnienia?',
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: RepeatFrequency.values.map((freq) {
                        return ChoiceChip(
                          label: Text(freq.label),
                          selected: cfg.repeatFrequency == freq,
                          onSelected: (_) =>
                              _update(cfg.copyWith(repeatFrequency: freq)),
                        );
                      }).toList(),
                    ),
                    if (isHourlyRepeat) ...[
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Liczba powtórzeń na odbiór',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${cfg.maxRepeats}×',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: cfg.maxRepeats.toDouble(),
                        min: 1,
                        max: 5,
                        divisions: 4,
                        label: '${cfg.maxRepeats}×',
                        onChanged: (v) =>
                            _update(cfg.copyWith(maxRepeats: v.round())),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: cfg.quietHoursEnabled,
                        onChanged: (v) =>
                            _update(cfg.copyWith(quietHoursEnabled: v)),
                        title: const Text(
                          'Cisza nocna (22:00 – 06:00)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: const Text(
                          'Pomijaj ponawiane przypomnienia w godzinach nocnych',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    const Divider(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: cfg.morningOfReminder,
                      onChanged: (v) =>
                          _update(cfg.copyWith(morningOfReminder: v)),
                      title: const Text(
                        'Ostatnie przypomnienie rano w dniu odbioru',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        'Przed graniczną godziną 7:00 (aktualnie: ${cfg.formattedMorningTime})',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (cfg.morningOfReminder)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _pickMorningTime(cfg),
                          icon: const Icon(Icons.wb_sunny_outlined, size: 17),
                          label: Text('Zmień godzinę (${cfg.formattedMorningTime})'),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 3. Fractions selector
            const _SectionTitle(
              icon: Icons.filter_alt_outlined,
              title: 'O których frakcjach przypominać?',
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: WasteFraction.values.map((f) {
                  final enabled = cfg.enabledFractions.contains(f);
                  return SwitchListTile(
                    value: enabled,
                    onChanged: (v) {
                      final nextSet = Set<WasteFraction>.from(cfg.enabledFractions);
                      if (v) {
                        nextSet.add(f);
                      } else if (nextSet.length > 1) {
                        nextSet.remove(f);
                      }
                      _update(cfg.copyWith(enabledFractions: nextSet));
                    },
                    secondary: FractionIconCircle(fraction: f, size: 36),
                    title: Text(
                      f.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      f.subtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 18),

            // 4. Live Queue Preview
            Row(
              children: [
                Expanded(
                  child: _SectionTitle(
                    icon: Icons.event_note_rounded,
                    title: isShowingSample
                        ? 'Symulacja harmonogramu alertów (Sty 2026)'
                        : 'Zaplanowane powiadomienia (${liveReminders.length})',
                  ),
                ),
                if (liveReminders.isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        setState(() => _previewSampleJan = !_previewSampleJan),
                    child: Text(_previewSampleJan ? 'Bieżące' : 'Symulacja'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (shownReminders.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Brak zaplanowanych powiadomień dla wybranych ustawień.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: shownReminders.map((r) {
                    final hhmm =
                        '${r.fireAt.hour.toString().padLeft(2, '0')}:${r.fireAt.minute.toString().padLeft(2, '0')}';
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: r.isMorningFinal
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.16)
                            : scheme.primary.withValues(alpha: 0.14),
                        child: Icon(
                          r.isMorningFinal
                              ? Icons.wb_sunny_rounded
                              : Icons.notifications_rounded,
                          size: 17,
                          color: r.isMorningFinal
                              ? const Color(0xFFD97706)
                              : scheme.primary,
                        ),
                      ),
                      title: Text(
                        r.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        '${TpKom2026Data.formatShortDate(r.fireAt)}, godz. $hhmm',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
