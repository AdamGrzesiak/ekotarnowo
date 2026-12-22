import 'package:material_ui/material_ui.dart';
import '../data/tpkom_2026_data.dart';
import '../models/waste_models.dart';

class LocationSelectionResult {
  const LocationSelectionResult({
    required this.locationId,
    this.streetName,
  });

  final String locationId;
  final String? streetName;
}

class LocationPickerView extends StatefulWidget {
  const LocationPickerView({
    super.key,
    required this.selectedLocationId,
    this.selectedStreetName,
    required this.onSelected,
    this.showQuickChips = true,
  });

  final String selectedLocationId;
  final String? selectedStreetName;
  final ValueChanged<LocationSelectionResult> onSelected;
  final bool showQuickChips;

  @override
  State<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<LocationPickerView> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = TpKom2026Data.search(_query);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          onChanged: (val) => setState(() => _query = val),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Wpisz miejscowość lub ulicę (np. Makowa, Baranowo)...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _controller.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
        ),
        if (widget.showQuickChips && _query.isEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: TpKom2026Data.popularLocationIds.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final id = TpKom2026Data.popularLocationIds[index];
                final loc = TpKom2026Data.findById(id);
                final isSelected =
                    widget.selectedLocationId == id && widget.selectedStreetName == null;
                return ChoiceChip(
                  label: Text(loc.shortName),
                  selected: isSelected,
                  onSelected: (_) => widget.onSelected(
                    LocationSelectionResult(locationId: id),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_off_outlined,
                          size: 40,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Nie znaleziono „$_query”',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Spróbuj wpisać nazwę miejscowości (np. Lusowo, Chyby) lub samej ulicy w Tarnowie Podgórnym.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = results[index];
                    final selected = entry.locationId == widget.selectedLocationId &&
                        entry.streetName == widget.selectedStreetName;
                    return _LocationEntryTile(
                      entry: entry,
                      selected: selected,
                      onTap: () => widget.onSelected(
                        LocationSelectionResult(
                          locationId: entry.locationId,
                          streetName: entry.streetName,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _LocationEntryTile extends StatelessWidget {
  const _LocationEntryTile({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final LocationSearchEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.12)
          : Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.6),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.18)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  entry.isStreet
                      ? Icons.signpost_outlined
                      : Icons.location_on_outlined,
                  size: 19,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: TextStyle(
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: scheme.primary, size: 22)
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    entry.isStreet ? 'Ulica' : 'Strefa',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<LocationSelectionResult?> showLocationPickerSheet(
  BuildContext context, {
  required String currentLocationId,
  String? currentStreetName,
}) {
  return showModalBottomSheet<LocationSelectionResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, _) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Zmień miejsce zamieszkania',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: LocationPickerView(
                  selectedLocationId: currentLocationId,
                  selectedStreetName: currentStreetName,
                  onSelected: (res) => Navigator.of(ctx).pop(res),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
