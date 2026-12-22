import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/waste_models.dart';
import '../services/app_state.dart';
import '../widgets/app_logo.dart';
import '../widgets/fraction_badge.dart';
import '../widgets/location_picker_sheet.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.appState,
    required this.onJumpToDate,
    required this.onOpenNotifications,
  });

  final AppState appState;
  final ValueChanged<DateTime> onJumpToDate;
  final VoidCallback onOpenNotifications;

  Future<void> _changeLocation(BuildContext context) async {
    final result = await showLocationPickerSheet(
      context,
      currentLocationId: appState.locationId,
      currentStreetName: appState.streetName,
    );
    if (result != null) {
      await appState.setLocation(
        result.locationId,
        streetName: result.streetName,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = DateTime(appState.now.year, appState.now.month, appState.now.day);
    final nextDay = appState.nextCollectionDay;
    final upcoming = appState.upcomingDays;
    final previewList = upcoming.isNotEmpty
        ? upcoming.take(5).toList()
        : appState.schedule.reversed.take(4).toList().reversed.toList();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top brand + address bar
                    Row(
                      children: [
                        const AppLogo(size: 40, showShadow: false),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'EkoTarnowo',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              Text(
                                'Gmina Tarnowo Podgórne · ${appState.dataset.year}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: onOpenNotifications,
                          tooltip: 'Ustawienia powiadomień',
                          icon: Icon(
                            appState.notificationConfig.enabled
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Tappable address selector chip
                    InkWell(
                      onTap: () => _changeLocation(context),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: theme.cardTheme.color,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              color: scheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    appState.displayAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (appState.location.note != null)
                                    Text(
                                      appState.location.note!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Zmień',
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: scheme.primary,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (appState.activeAnnouncements.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ...appState.activeAnnouncements.map((ann) {
                        final isWarn = ann.severity == 'warning';
                        final accent = isWarn
                            ? const Color(0xFFD97706)
                            : scheme.primary;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                isWarn
                                    ? Icons.campaign_rounded
                                    : Icons.info_outline_rounded,
                                color: accent,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ann.title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ann.body,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 16),

                    // Hero Next Collection Card
                    if (nextDay != null)
                      _NextCollectionHero(
                        day: nextDay,
                        today: today,
                        notifConfig: appState.notificationConfig,
                        onTap: () => onJumpToDate(nextDay.date),
                      ),

                    const SizedBox(height: 20),

                    // Per-fraction quick status grid
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Terminy wg frakcji',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          TpKom2026Data.formatShortDate(today),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.42,
                      children: [
                        WasteFraction.mixed,
                        WasteFraction.segregated,
                        WasteFraction.bio,
                        WasteFraction.bulky,
                      ].map((fraction) {
                        final target = appState.nextForFraction(fraction);
                        return _FractionSummaryCard(
                          fraction: fraction,
                          day: target,
                          today: today,
                          onTap: target == null
                              ? null
                              : () => onJumpToDate(target.date),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 22),

                    // Upcoming timeline
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          upcoming.isNotEmpty
                              ? 'Nadchodzące odbiory'
                              : 'Ostatnie odbiory w 2026',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          onPressed: () => onJumpToDate(
                            nextDay?.date ?? DateTime(2026, 1, 1),
                          ),
                          child: const Text('Pełny kalendarz'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...previewList.map(
                      (day) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _UpcomingDayCard(
                          day: day,
                          today: today,
                          onTap: () => onJumpToDate(day.date),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextCollectionHero extends StatelessWidget {
  const _NextCollectionHero({
    required this.day,
    required this.today,
    required this.notifConfig,
    required this.onTap,
  });

  final CollectionDay day;
  final DateTime today;
  final dynamic notifConfig;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final diff = TpKom2026Data.dayDifference(today, day.date);
    final isPast = diff < 0;
    final countdownText =
        isPast ? 'Ostatni w 2026' : TpKom2026Data.formatRelativeDays(diff);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F766E), Color(0xFF134E4A)],
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F766E).withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      isPast ? 'KONIEC ROKU 2026' : 'NAJBLIŻSZY ODBIÓR',
                      style: const TextStyle(
                        color: Color(0xFFCCFBF1),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: const Color(0xFFFDE68A).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      countdownText,
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                TpKom2026Data.formatPolishDate(day.date, withYear: false),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: day.items.map((item) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.fraction.icon, color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          item.note.isEmpty
                              ? item.fraction.label
                              : '${item.fraction.label} (${item.note})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 15,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Wystaw pojemniki przed posesję do godz. 7:00',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FractionSummaryCard extends StatelessWidget {
  const _FractionSummaryCard({
    required this.fraction,
    required this.day,
    required this.today,
    this.onTap,
  });

  final WasteFraction fraction;
  final CollectionDay? day;
  final DateTime today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final diff = day != null ? TpKom2026Data.dayDifference(today, day!.date) : null;
    final status = diff == null
        ? 'Wg strefy'
        : diff < 0
            ? 'Ostatni w 2026'
            : TpKom2026Data.formatRelativeDays(diff);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  FractionIconCircle(fraction: fraction, size: 32),
                  const Spacer(),
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: (diff != null && diff >= 0 && diff <= 2)
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fraction.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    day != null
                        ? TpKom2026Data.formatPolishDate(
                            day!.date,
                            withWeekday: false,
                            withYear: false,
                          )
                        : 'Brak w tabeli',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingDayCard extends StatelessWidget {
  const _UpcomingDayCard({
    required this.day,
    required this.today,
    required this.onTap,
  });

  final CollectionDay day;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final diff = TpKom2026Data.dayDifference(today, day.date);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      '${day.date.day}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                    Text(
                      TpKom2026Data.monthsShort[day.date.month - 1].toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          TpKom2026Data.weekdaysPl[day.date.weekday - 1],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          TpKom2026Data.formatRelativeDays(diff),
                          style: TextStyle(
                            fontSize: 12,
                            color: diff >= 0 && diff <= 2
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: day.items
                          .map(
                            (i) => FractionBadge(
                              fraction: i.fraction,
                              compact: true,
                              extraNote: i.note,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
