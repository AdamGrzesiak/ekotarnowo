import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../services/app_state.dart';
import '../widgets/app_logo.dart';
import '../widgets/location_picker_sheet.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0; // 0 = Welcome, 1 = Location, 2 = Notifications
  String _selectedLocationId = 'tp-a';
  String? _selectedStreet;
  bool _hasPickedLocation = false;
  NotificationConfig _notifConfig = const NotificationConfig();
  bool _saving = false;

  Future<void> _finish() async {
    setState(() => _saving = true);
    await widget.appState.completeOnboarding(
      locationId: _selectedLocationId,
      streetName: _selectedStreet,
      notificationConfig: _notifConfig,
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _notifConfig.hour, minute: _notifConfig.minute),
      helpText: 'Godzina przypomnienia',
    );
    if (picked != null) {
      setState(() {
        _notifConfig = _notifConfig.copyWith(hour: picked.hour, minute: picked.minute);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Progress header
              Row(
                children: [
                  if (_step > 0)
                    IconButton(
                      onPressed: () => setState(() => _step -= 1),
                      icon: const Icon(Icons.arrow_back_rounded),
                      tooltip: 'Wstecz',
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final active = i == _step;
                        final done = i < _step;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 7,
                          width: active ? 28 : 10,
                          decoration: BoxDecoration(
                            color: active || done
                                ? scheme.primary
                                : scheme.outlineVariant,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        );
                      }),
                    ),
                  ),
                  Text(
                    '${_step + 1}/3',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Step content
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: switch (_step) {
                    0 => _buildWelcomeStep(context),
                    1 => _buildLocationStep(context),
                    _ => _buildNotificationsStep(context),
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Bottom CTA
              if (_step == 0)
                FilledButton.icon(
                  key: const ValueKey('onboarding_start_btn'),
                  onPressed: () => setState(() => _step = 1),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Skonfiguruj mój adres'),
                )
              else if (_step == 1)
                FilledButton.icon(
                  key: const ValueKey('onboarding_location_next_btn'),
                  onPressed: _hasPickedLocation ? () => setState(() => _step = 2) : null,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(
                    _hasPickedLocation
                        ? 'Dalej: Ustaw powiadomienia'
                        : 'Wybierz miejscowość lub ulicę powyżej',
                  ),
                )
              else
                FilledButton.icon(
                  key: const ValueKey('onboarding_finish_btn'),
                  onPressed: _saving ? null : _finish,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: const Text('Zapisz i uruchom EkoTarnowo'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeStep(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SingleChildScrollView(
      key: const ValueKey('step_0'),
      child: Column(
        children: [
          const SizedBox(height: 18),
          const AppLogo(size: 108),
          const SizedBox(height: 22),
          Text(
            'EkoTarnowo',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Harmonogram odbioru odpadów 2026\ndla Gminy Tarnowo Podgórne',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 28),
          _FeatureHighlightRow(
            icon: Icons.location_on_outlined,
            title: 'Jednorazowa konfiguracja adresu',
            subtitle:
                'Wybierz miejscowość lub konkretną ulicę (107 ulic Tarnowa Podgórnego), a aplikacja zapamięta Twój harmonogram.',
          ),
          const SizedBox(height: 12),
          _FeatureHighlightRow(
            icon: Icons.notifications_active_outlined,
            title: 'Inteligentne przypomnienia',
            subtitle:
                'Ustaw z jakim wyprzedzeniem i jak często chcesz dostawać alerty przed wystawieniem pojemników do 7:00.',
          ),
          const SizedBox(height: 12),
          _FeatureHighlightRow(
            icon: Icons.widgets_outlined,
            title: 'Widget na ekran główny',
            subtitle:
                'Sprawdzaj najbliższy wywóz zmieszanych, segregowanych, BIO, choinek i gabarytów bez otwierania aplikacji.',
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pickedLoc = TpKom2026Data.findById(_selectedLocationId);
    final pickedLabel = _selectedStreet != null
        ? 'Tarnowo Podgórne – ul. $_selectedStreet'
        : pickedLoc.shortName;

    return Column(
      key: const ValueKey('step_1'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gdzie mieszkasz?',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Wybierz miejscowość lub wpisz nazwę swojej ulicy. Zawsze możesz to później zmienić w ustawieniach.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (_hasPickedLocation) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: scheme.primary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Wybrano: $pickedLabel',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: LocationPickerView(
            selectedLocationId: _hasPickedLocation ? _selectedLocationId : '',
            selectedStreetName: _selectedStreet,
            onSelected: (res) {
              setState(() {
                _selectedLocationId = res.locationId;
                _selectedStreet = res.streetName;
                _hasPickedLocation = true;
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsStep(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const leadOptions = [0, 1, 2, 3, 7];

    return SingleChildScrollView(
      key: const ValueKey('step_2'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Przypomnienia o wywozie',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ustaw wstępny rytm powiadomień. W zakładce Alerty dostosujesz także powtarzanie i wybrane frakcje.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              value: _notifConfig.enabled,
              onChanged: (v) => setState(
                () => _notifConfig = _notifConfig.copyWith(enabled: v),
              ),
              title: const Text(
                'Włącz powiadomienia',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Przypominaj o terminach przed godz. 7:00'),
              secondary: Icon(
                Icons.notifications_active_rounded,
                color: scheme.primary,
              ),
            ),
          ),
          if (_notifConfig.enabled) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jak wcześnie przypomnieć?',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: leadOptions.map((days) {
                        final label = switch (days) {
                          0 => 'W dniu odbioru',
                          1 => '1 dzień przed',
                          2 => '2 dni przed',
                          3 => '3 dni przed',
                          _ => '7 dni przed',
                        };
                        return ChoiceChip(
                          label: Text(label),
                          selected: _notifConfig.daysBefore == days,
                          onSelected: (_) => setState(
                            () => _notifConfig =
                                _notifConfig.copyWith(daysBefore: days),
                          ),
                        );
                      }).toList(),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Godzina powiadomienia',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Np. wieczorem przed wystawieniem kubła',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _pickTime,
                          icon: const Icon(Icons.schedule_rounded, size: 18),
                          label: Text(
                            _notifConfig.formattedTime,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text(
                      'Jak często ponawiać przypomnienie?',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: RepeatFrequency.values.map((freq) {
                        return ChoiceChip(
                          label: Text(freq.label),
                          selected: _notifConfig.repeatFrequency == freq,
                          onSelected: (_) => setState(
                            () => _notifConfig =
                                _notifConfig.copyWith(repeatFrequency: freq),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                value: _notifConfig.morningOfReminder,
                onChanged: (v) => setState(
                  () => _notifConfig = _notifConfig.copyWith(morningOfReminder: v),
                ),
                title: const Text(
                  'Poranny alert w dniu odbioru',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  'Dodatkowe przypomnienie o ${_notifConfig.formattedMorningTime} (przed 7:00)',
                ),
                secondary: const Icon(Icons.wb_sunny_outlined),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeatureHighlightRow extends StatelessWidget {
  const _FeatureHighlightRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
