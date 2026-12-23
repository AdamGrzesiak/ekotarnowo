import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/notification_config.dart';
import '../models/waste_models.dart';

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
    final future = upcomingDays.where((d) => !d.date.isBefore(today)).toList();
    final first = future.isNotEmpty ? future[0] : null;
    final second = future.length > 1 ? future[1] : null;
    final third = future.length > 2 ? future[2] : null;

    final countdown = first != null
        ? TpKom2026Data.formatRelativeDays(
            TpKom2026Data.dayDifference(today, first.date),
          )
        : '';

    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: config.compactSize ? 185 : double.infinity,
        constraints: const BoxConstraints(maxWidth: 380),
        padding: EdgeInsets.all(config.compactSize ? 12 : 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F766E), Color(0xFF134E4A)],
          ),
          borderRadius: BorderRadius.circular(config.compactSize ? 18 : 24),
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
                Expanded(
                  child: Text(
                    locationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFFCCFBF1),
                      fontSize: config.compactSize ? 11.5 : 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (config.showCountdown && countdown.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: config.compactSize ? 7 : 10,
                      vertical: config.compactSize ? 2 : 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: const Color(0xFFFDE68A).withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      countdown,
                      style: TextStyle(
                        color: const Color(0xFFFEF08A),
                        fontSize: config.compactSize ? 10.5 : 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: config.compactSize ? 6 : 12),
            Text(
              first?.summaryLabel() ?? 'Brak kolejnych terminów',
              maxLines: config.compactSize ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: config.compactSize ? 16 : 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                height: 1.15,
              ),
            ),
            SizedBox(height: config.compactSize ? 2 : 5),
            Text(
              first != null
                  ? TpKom2026Data.formatPolishDate(first.date, withYear: false)
                  : '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: config.compactSize ? 12.5 : 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!config.compactSize && second != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _NextMiniRow(day: second),
                    if (third != null) ...[
                      const SizedBox(height: 6),
                      _NextMiniRow(day: third),
                    ],
                  ],
                ),
              ),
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
          size: 16,
          color: const Color(0xFF99F6E4),
        ),
        const SizedBox(width: 8),
        Text(
          TpKom2026Data.formatShortDate(day.date),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            day.summaryLabel(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFCCFBF1),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
