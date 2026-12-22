import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/tpkom_2026_data.dart';
import '../models/waste_models.dart';
import '../services/app_state.dart';
import '../services/home_widget_service.dart';
import '../widgets/fraction_badge.dart';
import '../widgets/home_widget_preview.dart';
import '../widgets/location_picker_sheet.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.appState});

  final AppState appState;

  Future<void> _changeLocation(BuildContext context) async {
    final res = await showLocationPickerSheet(
      context,
      currentLocationId: appState.locationId,
      currentStreetName: appState.streetName,
    );
    if (res != null) {
      await appState.setLocation(res.locationId, streetName: res.streetName);
    }
  }

  Future<void> _pinWidget(BuildContext context) async {
    final pinned = await HomeWidgetService.instance.requestPinToHomeScreen();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          pinned
              ? 'Potwierdź dodanie widgetu EkoTarnowo na ekranie głównym.'
              : 'Przytrzymaj wolne miejsce na ekranie głównym telefonu → Widgety → wybierz „EkoTarnowo”.',
        ),
      ),
    );
  }

  Future<void> _checkUpdates(BuildContext context) async {
    final result = await appState.checkForScheduleUpdates();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(result.message ?? 'Sprawdzono aktualizacje harmonogramu.'),
      ),
    );
  }

  Future<void> _editScheduleUrl(BuildContext context) async {
    final controller = TextEditingController(text: appState.remoteScheduleUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adres pliku schedule.json'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Podaj publiczny adres HTTPS pliku schedule.json (np. z Firebase Hosting lub GitHub Pages). Aplikacja pobierze nowe terminy bez aktualizacji ze sklepu.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                hintText: 'https://twoja-domena.web.app/schedule.json',
                labelText: 'URL harmonogramu',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Zapisz'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved != null) {
      await appState.setRemoteScheduleUrl(saved);
      if (saved.isNotEmpty && context.mounted) {
        await _checkUpdates(context);
      }
    }
  }

  Future<void> _callHotline() async {
    final uri = Uri(scheme: 'tel', path: '+48618146430');
    await launchUrl(uri);
  }

  Future<void> _openWebsite() async {
    final uri = Uri.parse(TpKom2026Data.websiteUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wCfg = appState.widgetConfig;
    final previewDays = appState.upcomingDays.isNotEmpty
        ? appState.upcomingDays
        : appState.schedule.reversed.take(3).toList().reversed.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Widget, zasady i ustawienia')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          // 1. Home Screen Widget Studio
          const _HeaderLabel(
            icon: Icons.widgets_outlined,
            text: 'Widget na ekran główny',
          ),
          const SizedBox(height: 10),
          HomeWidgetPreviewCard(
            locationLabel: appState.displayAddress,
            upcomingDays: previewDays,
            config: wCfg,
            now: appState.now,
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: wCfg.showThreePickups,
                  onChanged: (v) => appState
                      .updateWidgetConfig(wCfg.copyWith(showThreePickups: v)),
                  title: const Text(
                    'Pokaż 3 najbliższe odbiory',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Wyświetl dwa kolejne terminy pod głównym odliczaniem',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  value: wCfg.showCountdown,
                  onChanged: (v) => appState
                      .updateWidgetConfig(wCfg.copyWith(showCountdown: v)),
                  title: const Text(
                    'Odliczanie dni na widgecie',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
                SwitchListTile(
                  value: wCfg.compactSize,
                  onChanged: (v) =>
                      appState.updateWidgetConfig(wCfg.copyWith(compactSize: v)),
                  title: const Text(
                    'Podgląd kompaktowy (2×2)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _pinWidget(context),
                      icon: const Icon(Icons.add_to_home_screen_rounded),
                      label: const Text('Dodaj widget na ekran główny'),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 2. OTA Schedule Updates & Background Sync
          const _HeaderLabel(
            icon: Icons.cloud_sync_outlined,
            text: 'Aktualizacje harmonogramu (OTA)',
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.verified_outlined, color: scheme.primary),
                  title: Text(
                    'Wersja ${appState.dataset.version} (rok ${appState.dataset.year})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${appState.isRemoteDataset ? "Źródło: zdalny schedule.json" : "Źródło: wbudowany pakiet offline"} · Auto-odświeżanie w tle co 12h',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.link_rounded),
                  title: const Text(
                    'Adres zdalnego harmonogramu',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    appState.remoteScheduleUrl.isEmpty
                        ? 'Nie ustawiono – kliknij, aby wkleić URL schedule.json'
                        : appState.remoteScheduleUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _editScheduleUrl(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: appState.checkingUpdates
                          ? null
                          : () => _checkUpdates(context),
                      icon: appState.checkingUpdates
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded),
                      label: Text(
                        appState.checkingUpdates
                            ? 'Sprawdzanie aktualizacji...'
                            : 'Sprawdź aktualizacje harmonogramu',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 3. App Settings
          const _HeaderLabel(
            icon: Icons.tune_rounded,
            text: 'Ustawienia aplikacji',
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.location_on_outlined, color: scheme.primary),
                  title: const Text(
                    'Miejsce zamieszkania',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    appState.displayAddressFull,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _changeLocation(context),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Motyw aplikacji',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_rounded, size: 17),
                              label: Text('System'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_outlined, size: 17),
                              label: Text('Jasny'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_outlined, size: 17),
                              label: Text('Ciemny'),
                            ),
                          ],
                          selected: {appState.themeMode},
                          onSelectionChanged: (s) =>
                              appState.setThemeMode(s.first),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text(
                    'Uruchom ponownie kreator startowy',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Powtórz jednorazową konfigurację adresu i powiadomień',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => appState.resetOnboarding(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 3. TP-KOM Rules & PSZOK
          const _HeaderLabel(
            icon: Icons.menu_book_outlined,
            text: 'Zasady zbiórki i PSZOK',
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                _RuleExpansionTile(
                  fraction: WasteFraction.mixed,
                  title: 'Odpady niesegregowane',
                  bullets: const [
                    'Przy braku bezpośredniego dostępu z ulicy wystaw pojemnik przed posesję do godz. 7:00.',
                    'W razie awarii sprzętu wywóz nastąpi w dniu następnym po terminie z harmonogramu.',
                    'Zwracaj uwagę na przesunięte terminy w okresach świątecznych.',
                  ],
                ),
                const Divider(height: 1),
                _RuleExpansionTile(
                  fraction: WasteFraction.segregated,
                  title: 'Segregowane, BIO i choinki',
                  bullets: const [
                    'Odpady segregowane wystaw przed nieruchomością w dniu odbioru do godz. 7:00.',
                    'Odpady BIO odbierane są WYŁĄCZNIE z pojemników.',
                    'Choinki świąteczne (jednorazowy odbiór) bez ziemi i doniczek.',
                    'Niewłaściwa segregacja skutkuje naklejką informacyjną i zgłoszeniem do Gminy.',
                  ],
                ),
                const Divider(height: 1),
                _RuleExpansionTile(
                  fraction: WasteFraction.bulky,
                  title: 'Wielkogabarytowe oraz RTV/AGD',
                  bullets: const [
                    'Wystaw przed posesję do godz. 7:00 – odpady wystawione później nie będą odbierane.',
                    'Odbierane: meble, dywany, sprzęt AGD/RTV oraz maks. 4 opony od auta osobowego.',
                    'Nie będą odbierane odpady remontowe i pobudowlane.',
                    'Dotyczy wyłącznie nieruchomości zamieszkałych opłacających podatek śmieciowy do Gminy.',
                  ],
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: const FractionIconCircle(
                    fraction: WasteFraction.trees,
                    size: 34,
                  ),
                  title: const Text(
                    'PSZOK – Rumianek i Baranowo',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    Text(
                      'Punkty Selektywnego Zbierania Odpadów Komunalnych w Rumianku i Baranowie przyjmują m.in.: odpady wielkogabarytowe, RTV/AGD, świetlówki, baterie, przeterminowane leki, opony osobowe, opakowania po farbach, beton i gruz, styropian opakowaniowy, papier, tworzywa sztuczne i metale, szkło oraz odpady zielone.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 4. Contact TP-KOM
          const _HeaderLabel(
            icon: Icons.support_agent_rounded,
            text: 'Kontakt TP-KOM',
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.call_rounded, color: scheme.primary),
                  title: const Text(
                    'Infolinia TP-KOM: ${TpKom2026Data.hotlinePhone}',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(TpKom2026Data.hotlineExtensions),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: _callHotline,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.public_rounded, color: scheme.primary),
                  title: const Text(
                    'Strona TP-KOM i godziny PSZOK',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text('www.tp-kom.pl'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: _openWebsite,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderLabel extends StatelessWidget {
  const _HeaderLabel({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.primary),
        const SizedBox(width: 7),
        Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _RuleExpansionTile extends StatelessWidget {
  const _RuleExpansionTile({
    required this.fraction,
    required this.title,
    required this.bullets,
  });

  final WasteFraction fraction;
  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExpansionTile(
      leading: FractionIconCircle(fraction: fraction, size: 34),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      children: bullets
          .map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w800)),
                  Expanded(
                    child: Text(
                      b,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
