import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/waste_models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/fraction_badge.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.appState,
    this.focusedDate,
  });

  final AppState appState;
  final DateTime? focusedDate;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late int _month; // 1..12
  late DateTime _selectedDate;
  bool _yearMode = false;
  final Set<WasteFraction> _activeFilters = WasteFraction.values.toSet();

  int get _year => widget.appState.dataset.year;

  @override
  void initState() {
    super.initState();
    final initial = widget.focusedDate ??
        (widget.appState.now.year == _year
            ? widget.appState.now
            : DateTime(_year, 1, 1));
    _month = initial.month;
    _selectedDate = DateTime(_year, initial.month, initial.day);
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusedDate != null &&
        widget.focusedDate != oldWidget.focusedDate) {
      setState(() {
        _yearMode = false;
        _month = widget.focusedDate!.month;
        _selectedDate = DateTime(
          _year,
          widget.focusedDate!.month,
          widget.focusedDate!.day,
        );
      });
    }
  }

  Map<String, CollectionDay> _scheduleMap() {
    final map = <String, CollectionDay>{};
    for (final day in widget.appState.schedule) {
      map[day.isoKey] = day;
    }
    return map;
  }

  String _isoKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final map = _scheduleMap();

    return Scaffold(
      appBar: AppBar(
        title: Text('Kalendarz $_year'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Miesiąc')),
                ButtonSegment(value: true, label: Text('Cały rok')),
              ],
              selected: {_yearMode},
              onSelectionChanged: (s) => setState(() => _yearMode = s.first),
            ),
          ),
        ],
      ),
      body: _yearMode
          ? _buildYearView(context)
          : _buildMonthView(context, scheme, map),
    );
  }

  Widget _buildMonthView(
    BuildContext context,
    ColorScheme scheme,
    Map<String, CollectionDay> map,
  ) {
    final today = DateTime(
      widget.appState.now.year,
      widget.appState.now.month,
      widget.appState.now.day,
    );
    final firstOfMonth = DateTime(_year, _month, 1);
    final daysInMonth = DateTime(_year, _month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Mon=1 -> 0

    final monthDays = widget.appState.schedule
        .where((d) => d.date.month == _month)
        .map(
          (d) => CollectionDay(
            date: d.date,
            items: d.items
                .where((i) => _activeFilters.contains(i.fraction))
                .toList(),
          ),
        )
        .where((d) => d.items.isNotEmpty)
        .toList();

    final selectedCollection = map[_isoKey(_selectedDate)];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // Fraction filter chips
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: WasteFraction.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final f = WasteFraction.values[index];
              final selected = _activeFilters.contains(f);
              final palette = AppTheme.paletteFor(f, Theme.of(context).brightness);
              return FilterChip(
                selected: selected,
                showCheckmark: false,
                avatar: Icon(f.icon, size: 16, color: palette.dot),
                label: Text(f.label),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _activeFilters.add(f);
                    } else if (_activeFilters.length > 1) {
                      _activeFilters.remove(f);
                    }
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Month selector row
        Row(
          children: [
            IconButton.outlined(
              onPressed: () => setState(() {
                _month = _month == 1 ? 12 : _month - 1;
                _selectedDate = DateTime(_year, _month, 1);
              }),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                '${TpKom2026Data.monthsPl[_month - 1]} $_year',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton.outlined(
              onPressed: () => setState(() {
                _month = _month == 12 ? 1 : _month + 1;
                _selectedDate = DateTime(_year, _month, 1);
              }),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 12-month quick jump strip
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 12,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final m = idx + 1;
              final active = m == _month;
              final hasSpecial = widget.appState.schedule.any(
                (d) =>
                    d.date.month == m &&
                    (d.hasFraction(WasteFraction.bulky) ||
                        d.hasFraction(WasteFraction.trees)),
              );
              return InkWell(
                onTap: () => setState(() {
                  _month = m;
                  _selectedDate = DateTime(_year, m, 1);
                }),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active
                        ? scheme.primary
                        : Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active
                          ? scheme.primary
                          : scheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        TpKom2026Data.monthsShort[idx],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      if (hasSpecial) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFFEA580C),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Calendar grid card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: TpKom2026Data.weekdaysShort
                      .map(
                        (w) => Expanded(
                          child: Center(
                            child: Text(
                              w,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: leadingBlanks + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 0.88,
                  ),
                  itemBuilder: (context, index) {
                    if (index < leadingBlanks) return const SizedBox.shrink();
                    final dayNum = index - leadingBlanks + 1;
                    final dt = DateTime(_year, _month, dayNum);
                    final isToday = dt == today;
                    final isSelected = dt == _selectedDate;
                    final dayEntry = map[_isoKey(dt)];
                    final items = dayEntry == null
                        ? const <CollectionItem>[]
                        : dayEntry.items
                            .where((i) => _activeFilters.contains(i.fraction))
                            .toList();

                    return InkWell(
                      onTap: () => setState(() => _selectedDate = dt),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? scheme.primary.withValues(alpha: 0.14)
                              : isToday
                                  ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? scheme.primary
                                : isToday
                                    ? scheme.primary.withValues(alpha: 0.45)
                                    : scheme.outlineVariant.withValues(alpha: 0.4),
                            width: isSelected ? 1.6 : 1,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: isToday
                                  ? BoxDecoration(
                                      color: scheme.primary,
                                      shape: BoxShape.circle,
                                    )
                                  : null,
                              child: Text(
                                '$dayNum',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isToday || items.isNotEmpty
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: isToday
                                      ? scheme.onPrimary
                                      : (dt.weekday >= 6
                                          ? scheme.onSurfaceVariant
                                          : scheme.onSurface),
                                ),
                              ),
                            ),
                            if (items.isNotEmpty)
                              Wrap(
                                spacing: 3,
                                runSpacing: 2,
                                alignment: WrapAlignment.center,
                                children: items.map((it) {
                                  final pal = AppTheme.paletteFor(
                                    it.fraction,
                                    Theme.of(context).brightness,
                                  );
                                  return Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: pal.dot,
                                      shape: BoxShape.circle,
                                    ),
                                  );
                                }).toList(),
                              )
                            else
                              const SizedBox(height: 7),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Selected Day Detail Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'WYBRANY DZIEŃ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            TpKom2026Data.formatPolishDate(_selectedDate),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Chip(
                      label: Text(
                        TpKom2026Data.formatRelativeDays(
                          TpKom2026Data.dayDifference(today, _selectedDate),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const Divider(height: 20),
                if (selectedCollection == null || selectedCollection.items.isEmpty)
                  Text(
                    'W tym dniu nie zaplanowano odbioru odpadów dla wybranej strefy.',
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else
                  ...selectedCollection.items.map((item) {
                    final pal = AppTheme.paletteFor(
                      item.fraction,
                      Theme.of(context).brightness,
                    );
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: pal.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: pal.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(item.fraction.icon, color: pal.dot, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.note.isEmpty
                                      ? item.fraction.label
                                      : '${item.fraction.label} (${item.note})',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: pal.fg,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.fraction.pickupInstruction,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: pal.fg.withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Month summary list
        Text(
          'Wszystkie odbiory · ${TpKom2026Data.monthsPl[_month - 1]} (${monthDays.length})',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ...monthDays.map(
          (d) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => setState(() => _selectedDate = d.date),
              leading: CircleAvatar(
                backgroundColor: scheme.primary.withValues(alpha: 0.12),
                foregroundColor: scheme.primary,
                child: Text(
                  '${d.date.day}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              title: Text(
                TpKom2026Data.weekdaysPl[d.date.weekday - 1],
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: d.items
                      .map(
                        (i) => FractionBadge(
                          fraction: i.fraction,
                          compact: false,
                          extraNote: i.note,
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildYearView(BuildContext context) {
    final counts = <WasteFraction, int>{
      for (final f in WasteFraction.values) f: 0,
    };
    for (final d in widget.appState.schedule) {
      for (final i in d.items) {
        counts[i.fraction] = (counts[i.fraction] ?? 0) + 1;
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: WasteFraction.values.map((f) {
            final pal = AppTheme.paletteFor(f, Theme.of(context).brightness);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: pal.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: pal.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(f.icon, size: 15, color: pal.dot),
                  const SizedBox(width: 6),
                  Text(
                    '${f.label}: ${counts[f]}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: pal.fg,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        ...List.generate(12, (idx) {
          final m = idx + 1;
          final days =
              widget.appState.schedule.where((d) => d.date.month == m).toList();
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${TpKom2026Data.monthsPl[idx]} $_year',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${days.length} dni',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  ...days.map(
                    (d) => InkWell(
                      onTap: () => setState(() {
                        _yearMode = false;
                        _month = m;
                        _selectedDate = d.date;
                      }),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 78,
                              child: Text(
                                '${d.date.day.toString().padLeft(2, '0')}.${m.toString().padLeft(2, '0')} (${TpKom2026Data.weekdaysShort[d.date.weekday - 1]})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: d.items
                                    .map(
                                      (i) => FractionBadge(
                                        fraction: i.fraction,
                                        compact: false,
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
