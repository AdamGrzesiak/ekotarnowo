import 'package:material_ui/material_ui.dart';
import '../models/waste_models.dart';
import '../theme/app_theme.dart';

class FractionBadge extends StatelessWidget {
  const FractionBadge({
    super.key,
    required this.fraction,
    this.compact = false,
    this.extraNote,
  });

  final WasteFraction fraction;
  final bool compact;
  final String? extraNote;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.paletteFor(fraction, Theme.of(context).brightness);
    final label = compact ? fraction.shortLabel : fraction.label;
    final fullLabel =
        (extraNote != null && extraNote!.isNotEmpty) ? '$label ($extraNote)' : label;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(compact ? 7 : 10),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            fraction.icon,
            size: compact ? 13 : 15,
            color: palette.dot,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              fullLabel,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w600,
                color: palette.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FractionIconCircle extends StatelessWidget {
  const FractionIconCircle({
    super.key,
    required this.fraction,
    this.size = 40,
  });

  final WasteFraction fraction;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.paletteFor(fraction, Theme.of(context).brightness);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: palette.border),
      ),
      alignment: Alignment.center,
      child: Icon(
        fraction.icon,
        color: palette.dot,
        size: size * 0.54,
      ),
    );
  }
}
