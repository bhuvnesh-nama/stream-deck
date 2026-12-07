import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/deck_models.dart';
import '../theme/deck_theme.dart';
import 'rotary_knob.dart';

class DeckKeycap extends StatelessWidget {
  const DeckKeycap({
    super.key,
    required this.item,
    required this.telemetry,
    required this.isEditMode,
    required this.isLocked,
    required this.onTap,
    required this.onEditTap,
    this.onSliderChanged,
    this.onCounterChanged,
  });

  final DeckButtonItem item;
  final StreamTelemetry telemetry;
  final bool isEditMode;
  final bool isLocked;
  final VoidCallback onTap;
  final VoidCallback onEditTap;
  final ValueChanged<double>? onSliderChanged;
  final ValueChanged<int>? onCounterChanged;

  @override
  Widget build(BuildContext context) {
    final active = item.isActive;
    final accent = item.accentColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (isEditMode) {
          HapticFeedback.selectionClick();
          onEditTap();
          return;
        }
        if (isLocked) {
          HapticFeedback.heavyImpact();
          return;
        }
        HapticFeedback.mediumImpact();
        onTap();
      },
      onLongPress: () {
        HapticFeedback.heavyImpact();
        onEditTap();
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: _buildMinimalVisual(context, active, accent),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: DeckTheme.textSecondary,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalVisual(BuildContext context, bool active, Color accent) {
    switch (item.type) {
      case DeckItemType.knob:
        return RotaryKnob(
          value: item.value,
          accentColor: accent,
          isActive: item.isActive,
          isLocked: isLocked || isEditMode,
          compact: item.colSpan == 1 && item.rowSpan == 1,
          centerIcon: item.icon,
          onChanged: (v) => onSliderChanged?.call(v),
          onTapCenter: onTap,
        );
      case DeckItemType.slider:
        return _buildSliderVisual(accent);
      case DeckItemType.telemetry:
      case DeckItemType.counter:
      case DeckItemType.folder:
      case DeckItemType.button:
        if (item.iconBytes != null) {
          return Image.memory(
            item.iconBytes!,
            width: 38,
            height: 38,
            fit: BoxFit.contain,
          );
        }
        return Icon(
          item.icon,
          size: 36,
          color: active ? accent : DeckTheme.textPrimary,
          shadows: const [
            Shadow(
              color: DeckTheme.neuLightShadow,
              offset: Offset(-2, -2),
              blurRadius: 4,
            ),
            Shadow(
              color: DeckTheme.neuDarkShadow,
              offset: Offset(3, 3),
              blurRadius: 6,
            ),
          ],
        );
    }
  }

  Widget _buildSliderVisual(Color accent) {
    final percent = (item.value * 100).round();

    return Column(
      children: [
        Text(
          item.isActive ? '$percent%' : 'MUTE',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: item.isActive ? accent : DeckTheme.liveRed,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: isLocked || isEditMode
                    ? null
                    : (details) {
                        final height = constraints.maxHeight;
                        if (height <= 0) return;
                        final delta = -details.delta.dy / height;
                        final next = (item.value + delta).clamp(0.0, 1.0);
                        onSliderChanged?.call(next);
                      },
                child: Center(
                  child: Container(
                    width: 18,
                    height: double.infinity,
                    decoration: DeckTheme.neuConcave(radius: 10),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor:
                            item.isActive ? item.value.clamp(0.08, 1.0) : 0.08,
                        widthFactor: 1.0,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: item.isActive ? accent : DeckTheme.liveRed,
                          ),
                        ),
                      ),
                    ),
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
