import 'package:material_ui/material_ui.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';
import '../services/app_state.dart';
import '../widgets/fraction_badge.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Future<void> _update(NotificationConfig next) async {
    await widget.appState.updateNotificationConfig(next);
  }

  Future<void> _pickPrimaryTime(NotificationConfig cfg) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cfg.hour, minute: cfg.minute),
      helpText: 'Godzina przypomnienia',
    );
    if (picked != null) {
      await _update(cfg.copyWith(hour: picked.hour, minute: picked.minute));
    }
  }

  Future<void> _pickMorningTime(NotificationConfig cfg) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cfg.morningHour, minute: cfg.morningMinute),
      helpText: 'Godzina porannego przypomnienia',
    );
    if (picked != null) {
      await _update(
        cfg.copyWith(morningHour: picked.hour, morningMinute: picked.minute),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cfg = widget.appState.notificationConfig;

    const simpleFrequencies = [
      RepeatFrequency.once,
      RepeatFrequency.dailyUntilPickup,
      RepeatFrequency.every3Hours,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Powiadomienia')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // Master switch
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
                    ? '${cfg.leadLabel} o ${cfg.formattedTime}'
                    : 'Powiadomienia są wyłączone',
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
            const SizedBox(height: 14),

            // Simplified timing & repeat card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kiedy przypomnieć?',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [0, 1, 2, 3].map((days) {
                        final label = switch (days) {
                          0 => 'W dniu odbioru',
                          1 => '1 dzień przed',
                          2 => '2 dni przed',
                          _ => '3 dni przed',
                        };
                        return ChoiceChip(
                          label: Text(label),
                          selected: cfg.daysBefore == days,
                          onSelected: (_) {
                            int nextHour = cfg.hour;
                            int nextMinute = cfg.minute;
                            if (days == 0 && nextHour >= 7) {
                              nextHour = 6;
                              nextMinute = 0;
                            } else if (days > 0 && cfg.daysBefore == 0 && nextHour < 7) {
                              nextHour = 19;
                              nextMinute = 0;
                            }
                            _update(cfg.copyWith(
                              daysBefore: days,
                              hour: nextHour,
                              minute: nextMinute,
                            ));
                          },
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
                                'Godzina przypomnienia',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              if (cfg.daysBefore == 0 && cfg.hour >= 7) ...[
                                const SizedBox(height: 2),
                                const Text(
                                  'W dniu odbioru śmieci odbierane są od 7:00 – ustaw godzinę przed 7:00.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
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
                    const Divider(height: 24),
                    const Text(
                      'Częstotliwość',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: simpleFrequencies.map((freq) {
                        final label = switch (freq) {
                          RepeatFrequency.once => 'Raz',
                          RepeatFrequency.dailyUntilPickup => 'Codziennie do odbioru',
                          _ => 'Co 3 godz.',
                        };
                        return ChoiceChip(
                          label: Text(label),
                          selected: cfg.repeatFrequency == freq,
                          onSelected: (_) =>
                              _update(cfg.copyWith(repeatFrequency: freq)),
                        );
                      }).toList(),
                    ),
                    if (cfg.daysBefore > 0) ...[
                      const Divider(height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: cfg.morningOfReminder,
                        onChanged: (v) =>
                            _update(cfg.copyWith(morningOfReminder: v)),
                        title: const Text(
                          'Dodatkowo rano w dniu odbioru',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          'O godz. ${cfg.formattedMorningTime}',
                          style: const TextStyle(fontSize: 12.5),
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
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Waste types selector
            Row(
              children: [
                Icon(Icons.delete_outline_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 7),
                const Text(
                  'O jakich odpadach przypominać?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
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
          ],

          const SizedBox(height: 18),

          // Custom monthly reminder (e.g. chosen day of month for waste fee or own reminder)
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 7),
              const Text(
                'Niestandardowe przypomnienie',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: cfg.customMonthlyEnabled,
                  onChanged: (v) =>
                      _update(cfg.copyWith(customMonthlyEnabled: v)),
                  title: const Text(
                    'Wybrany dzień miesiąca',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    cfg.customMonthlyEnabled
                        ? '${cfg.customMonthlyDay}. dnia każdego miesiąca o ${cfg.formattedCustomMonthlyTime}'
                        : 'Np. przypomnienie o opłacie za odpady',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                if (cfg.customMonthlyEnabled) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Dzień miesiąca',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            DropdownButton<int>(
                              value: cfg.customMonthlyDay.clamp(1, 28),
                              underline: const SizedBox.shrink(),
                              items: List.generate(28, (i) => i + 1)
                                  .map(
                                    (d) => DropdownMenuItem<int>(
                                      value: d,
                                      child: Text(
                                        '$d. dzień',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (d) {
                                if (d != null) {
                                  _update(cfg.copyWith(customMonthlyDay: d));
                                }
                              },
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Godzina',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay(
                                    hour: cfg.customMonthlyHour,
                                    minute: cfg.customMonthlyMinute,
                                  ),
                                  helpText: 'Godzina przypomnienia',
                                );
                                if (picked != null) {
                                  await _update(
                                    cfg.copyWith(
                                      customMonthlyHour: picked.hour,
                                      customMonthlyMinute: picked.minute,
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.access_time_rounded, size: 18),
                              label: Text(
                                cfg.formattedCustomMonthlyTime,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Treść przypomnienia',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            cfg.customMonthlyLabel,
                            style: const TextStyle(fontSize: 13),
                          ),
                          trailing: const Icon(Icons.edit_outlined, size: 18),
                          onTap: () async {
                            final controller =
                                TextEditingController(text: cfg.customMonthlyLabel);
                            final saved = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Treść przypomnienia'),
                                content: TextField(
                                  controller: controller,
                                  maxLength: 80,
                                  decoration: const InputDecoration(
                                    hintText: 'np. Opłata za odbiór odpadów',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text('Anuluj'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.of(ctx)
                                        .pop(controller.text.trim()),
                                    child: const Text('Zapisz'),
                                  ),
                                ],
                              ),
                            );
                            controller.dispose();
                            if (saved != null && saved.isNotEmpty) {
                              await _update(
                                cfg.copyWith(customMonthlyLabel: saved),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
