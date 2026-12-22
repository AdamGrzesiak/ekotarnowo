import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';
import 'app_logo.dart';

class HomeWidgetPreviewCard extends StatelessWidget {
  const HomeWidgetPreviewCard({
    super.key,
    required this.locationLabel,
    required this.upcomingDays,
    required this.config,
    required this.now,
  });

  final String locationLabel;
  final List<CollectionDay> upcomingDays;
  final HomeWidgetConfig config;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final first = upcomingDays.isNotEmpty ? upcomingDays[0] : null;
    final second = upcomingDays.length > 1 ? upcomingDays[1] : null;
    final third = upcomingDays.length > 2 ? upcomingDays[2] : null;

    final countdown = first != null
        ? (first.date.isBefore(today)
            ? 'Ostatni w 2026'
            : TpKom2026Data.formatRelativeDays(
                TpKom2026Data.dayDifference(today, first.date),
              ))
        : '';

    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: config.compactSize ? 210 : double.infinity,
        constraints: const BoxConstraints(maxWidth: 360),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F766E), Color(0xFF134E4A)],
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F766E).withValues(alpha: 0.30),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const AppLogo(size: 20, showShadow: false),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'EkoTarnowo',
                    style: TextStyle(
                      color: Color(0xFFCCFBF1),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (config.showCountdown && countdown.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      countdown,
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              locationLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF99F6E4),
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              first?.summaryLabel() ?? 'Brak zaplanowanych odbiorów',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              first != null
                  ? '${TpKom2026Data.formatPolishDate(first.date, withYear: false)} · do 7:00'
                  : 'Harmonogram 2026',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 12.5,
              ),
            ),
            if (!config.compactSize && config.showThreePickups && second != null) ...[
              const SizedBox(height: 10),
              Divider(color: Colors.white.withValues(alpha: 0.18), height: 1),
              const SizedBox(height: 8),
              _NextMiniRow(day: second),
              if (third != null) ...[
                const SizedBox(height: 4),
                _NextMiniRow(day: third),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _NextMiniRow extends StatelessWidget {
  const _NextMiniRow({required this.day});
  final CollectionDay day;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          day.items.first.fraction.icon,
          size: 13,
          color: const Color(0xFF99F6E4),
        ),
        const SizedBox(width: 6),
        Text(
          TpKom2026Data.formatShortDate(day.date),
          style: const TextStyle(
            color: Color(0xFFCCFBF1),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            day.summaryLabel(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }
}
