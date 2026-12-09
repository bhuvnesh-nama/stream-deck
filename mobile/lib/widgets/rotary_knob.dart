import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/deck_theme.dart';

/// A hardware-style rotary volume knob that turns smoothly as you
/// rotate your finger around its circle without PageView stealing the drag.
class RotaryKnob extends StatefulWidget {
  const RotaryKnob({
    super.key,
    required this.value,
    required this.accentColor,
    required this.isActive,
    required this.isLocked,
    required this.onChanged,
    required this.onTapCenter,
    this.centerIcon,
    this.compact = false,
  });

  final double value; // 0.0 to 1.0
  final Color accentColor;
  final bool isActive;
  final bool isLocked;
  final ValueChanged<double> onChanged;
  final VoidCallback onTapCenter;
  final IconData? centerIcon;
  final bool compact;

  @override
  State<RotaryKnob> createState() => _RotaryKnobState();
}

class _RotaryKnobState extends State<RotaryKnob> {
  double? _lastAngle;
  int _lastHapticStep = -1;

  static const double _startAngle = 135 * math.pi / 180;
  static const double _sweepAngle = 270 * math.pi / 180;

  void _emitValue(double next) {
    final clamped = next.clamp(0.0, 1.0);
    final step = (clamped * 25).round();
    if (step != _lastHapticStep) {
      _lastHapticStep = step;
      HapticFeedback.selectionClick();
    }
    widget.onChanged(clamped);
  }

  void _onPanStart(DragStartDetails details, Size size) {
    if (widget.isLocked) return;
    final center = Offset(size.width / 2, size.height / 2);
    final offset = details.localPosition - center;
    _lastAngle = math.atan2(offset.dy, offset.dx);
    _lastHapticStep = (widget.value * 25).round();
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (widget.isLocked) return;
    final center = Offset(size.width / 2, size.height / 2);
    final offset = details.localPosition - center;

    if (offset.distance >= 4.0 && _lastAngle != null) {
      final angle = math.atan2(offset.dy, offset.dx);
      var diff = angle - _lastAngle!;
      if (diff > math.pi) diff -= 2 * math.pi;
      if (diff < -math.pi) diff += 2 * math.pi;
      _lastAngle = angle;

      if (diff.abs() < 1.2) {
        _emitValue(widget.value + (diff / _sweepAngle));
      }
      return;
    }

    _emitValue(widget.value - (details.delta.dy / 100.0));
  }

  void _onPanEnd(DragEndDetails _) {
    _lastAngle = null;
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.isActive ? widget.accentColor : DeckTheme.liveRed;
    final percent = (widget.value * 100).round();

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        final size = Size(side, side);

        return Center(
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              _EagerPanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<_EagerPanGestureRecognizer>(
                () => _EagerPanGestureRecognizer(),
                (_EagerPanGestureRecognizer instance) {
                  instance.onStart = (d) => _onPanStart(d, size);
                  instance.onUpdate = (d) => _onPanUpdate(d, size);
                  instance.onEnd = _onPanEnd;
                },
              ),
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                () => TapGestureRecognizer(),
                (TapGestureRecognizer instance) {
                  instance.onTap = widget.isLocked ? null : widget.onTapCenter;
                },
              ),
            },
            child: SizedBox(
              width: side,
              height: side,
              child: CustomPaint(
                painter: _RotaryKnobPainter(
                  value: widget.isActive ? widget.value : 0.0,
                  rawValue: widget.value,
                  accentColor: activeColor,
                  isActive: widget.isActive,
                  startAngle: _startAngle,
                  sweepAngle: _sweepAngle,
                  compact: widget.compact,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!widget.compact && widget.centerIcon != null) ...[
                        Icon(
                          widget.isActive
                              ? widget.centerIcon
                              : Icons.volume_off_rounded,
                          size: (side * 0.16).clamp(11.0, 20.0),
                          color: activeColor,
                        ),
                        const SizedBox(height: 1),
                      ],
                      Text(
                        widget.isActive ? '$percent%' : 'MUTE',
                        style: TextStyle(
                          fontSize: widget.compact
                              ? (side * 0.19).clamp(9.0, 12.0)
                              : (side * 0.16).clamp(10.0, 16.0),
                          fontWeight: FontWeight.w800,
                          color: widget.isActive
                              ? DeckTheme.textPrimary
                              : DeckTheme.liveRed,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Immediately claims the gesture arena so ancestor PageView never steals
/// horizontal/circular finger movement around the volume knob.
class _EagerPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _RotaryKnobPainter extends CustomPainter {
  _RotaryKnobPainter({
    required this.value,
    required this.rawValue,
    required this.accentColor,
    required this.isActive,
    required this.startAngle,
    required this.sweepAngle,
    required this.compact,
  });

  final double value;
  final double rawValue;
  final Color accentColor;
  final bool isActive;
  final double startAngle;
  final double sweepAngle;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final tickCount = compact ? 15 : 25;
    final tickOuterR = radius - 2;
    final tickInnerR = radius - (compact ? 6 : 9);

    for (var i = 0; i < tickCount; i++) {
      final t = i / (tickCount - 1);
      final angle = startAngle + t * sweepAngle;
      final lit = isActive && t <= value + 0.005;

      final p1 = Offset(
        center.dx + math.cos(angle) * tickInnerR,
        center.dy + math.sin(angle) * tickInnerR,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * tickOuterR,
        center.dy + math.sin(angle) * tickOuterR,
      );

      final tickPaint = Paint()
        ..color =
            lit ? accentColor : DeckTheme.keycapBorder.withValues(alpha: 0.7)
        ..strokeWidth = compact ? 1.8 : 2.4
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, tickPaint);
    }

    final knobRadius = radius - (compact ? 9 : 14);
    if (knobRadius <= 4) return;

    final lightShadow = Paint()
      ..color = DeckTheme.neuLightShadow.withValues(alpha: 0.75)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawCircle(
      Offset(center.dx - 4, center.dy - 4),
      knobRadius,
      lightShadow,
    );

    final darkShadow = Paint()
      ..color = DeckTheme.neuDarkShadow.withValues(alpha: 0.95)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(
      Offset(center.dx + 4, center.dy + 4),
      knobRadius,
      darkShadow,
    );

    final bodyRect = Rect.fromCircle(center: center, radius: knobRadius);
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF232734),
          Color(0xFF191C24),
        ],
      ).createShader(bodyRect);
    canvas.drawCircle(center, knobRadius, bodyPaint);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = isActive
          ? accentColor.withValues(alpha: 0.45)
          : DeckTheme.neuLightShadow.withValues(alpha: 0.45);
    canvas.drawCircle(center, knobRadius, rimPaint);

    final pointerAngle = startAngle + rawValue * sweepAngle;
    final notchOuter = knobRadius - (compact ? 2.5 : 4);
    final notchInner = knobRadius - (compact ? 6.5 : 10);

    final np1 = Offset(
      center.dx + math.cos(pointerAngle) * notchInner,
      center.dy + math.sin(pointerAngle) * notchInner,
    );
    final np2 = Offset(
      center.dx + math.cos(pointerAngle) * notchOuter,
      center.dy + math.sin(pointerAngle) * notchOuter,
    );

    final notchPaint = Paint()
      ..color = accentColor
      ..strokeWidth = compact ? 2.2 : 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(np1, np2, notchPaint);
  }

  @override
  bool shouldRepaint(covariant _RotaryKnobPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.rawValue != rawValue ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isActive != isActive ||
        oldDelegate.compact != compact;
  }
}
