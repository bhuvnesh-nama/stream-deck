import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/deck_models.dart';
import '../theme/deck_theme.dart';
import 'rotary_knob.dart';

class DeckKeycap extends StatefulWidget {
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
  State<DeckKeycap> createState() => _DeckKeycapState();
}

class _DeckKeycapState extends State<DeckKeycap> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (widget.isLocked && !widget.isEditMode) return;
    if (_isPressed != pressed) {
      setState(() => _isPressed = pressed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final active = item.isActive;
    final accent = item.accentColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        _setPressed(true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () {
        if (widget.isEditMode) {
          HapticFeedback.selectionClick();
          widget.onEditTap();
          return;
        }
        if (widget.isLocked) {
          HapticFeedback.heavyImpact();
          return;
        }
        widget.onTap();
      },
      onLongPress: () {
        _setPressed(false);
        HapticFeedback.heavyImpact();
        widget.onEditTap();
      },
      child: Container(
        decoration: widget.isEditMode
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: DeckTheme.creatorPurple.withValues(alpha: 0.45),
                  width: 1,
                ),
              )
            : null,
        padding: widget.isEditMode ? const EdgeInsets.all(4) : EdgeInsets.zero,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: AnimatedOpacity(
                opacity: _isPressed ? 0.72 : 1.0,
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                child: AnimatedScale(
                  scale: _isPressed ? 0.90 : 1.0,
                  duration: const Duration(milliseconds: 110),
                  curve: Curves.easeOutCubic,
                  child: _buildMinimalVisual(context, active, accent),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedOpacity(
              opacity: _isPressed ? 0.65 : 1.0,
              duration: const Duration(milliseconds: 90),
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: DeckTheme.textPrimary.withValues(alpha: 0.85),
                  height: 1.05,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalVisual(BuildContext context, bool active, Color accent) {
    final item = widget.item;
    switch (item.type) {
      case DeckItemType.knob:
        return RotaryKnob(
          value: item.value,
          accentColor: accent,
          isActive: item.isActive,
          isLocked: widget.isLocked || widget.isEditMode,
          compact: item.colSpan == 1 && item.rowSpan == 1,
          centerIcon: item.icon,
          onChanged: (v) => widget.onSliderChanged?.call(v),
          onTapCenter: widget.onTap,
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
            width: 32,
            height: 32,
            fit: BoxFit.contain,
          );
        }
        switch (item.iconName) {
          case 'youtube':
            return const SizedBox(
              width: 34,
              height: 24,
              child: CustomPaint(painter: _YouTubeLogoPainter()),
            );
          case 'chrome':
            return const SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(painter: _ChromeLogoPainter()),
            );
          case 'obs':
            return const SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(painter: _ObsLogoPainter()),
            );
          case 'spotify':
            return const SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(painter: _SpotifyLogoPainter()),
            );
          case 'discord':
            return const SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(painter: _DiscordLogoPainter()),
            );
        }
        return Icon(
          item.icon,
          size: 28,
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
    final item = widget.item;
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
                onVerticalDragUpdate: widget.isLocked || widget.isEditMode
                    ? null
                    : (details) {
                        final height = constraints.maxHeight;
                        if (height <= 0) return;
                        final delta = -details.delta.dy / height;
                        final next = (item.value + delta).clamp(0.0, 1.0);
                        widget.onSliderChanged?.call(next);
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

class _YouTubeLogoPainter extends CustomPainter {
  const _YouTubeLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(9),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFFFF0033));
    final cx = size.width / 2;
    final cy = size.height / 2;
    final path = Path()
      ..moveTo(cx - 4.5, cy - 6.5)
      ..lineTo(cx + 7.5, cy)
      ..lineTo(cx - 4.5, cy + 6.5)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ChromeLogoPainter extends CustomPainter {
  const _ChromeLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawArc(rect, -2.6, 2.1, true, Paint()..color = const Color(0xFFEA4335));
    canvas.drawArc(rect, -0.5, 2.1, true, Paint()..color = const Color(0xFFFBBC05));
    canvas.drawArc(rect, 1.6, 2.1, true, Paint()..color = const Color(0xFF34A853));
    canvas.drawCircle(center, r * 0.44, Paint()..color = Colors.white);
    canvas.drawCircle(center, r * 0.34, Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ObsLogoPainter extends CustomPainter {
  const _ObsLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(center, r, Paint()..color = const Color(0xFF1E222B));
    canvas.drawCircle(
      center,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.8),
    );
    final bladePaint = Paint()..color = Colors.white;
    for (var i = 0; i < 3; i++) {
      final angle = -math.pi / 2 + i * (2 * math.pi / 3);
      final bx = center.dx + math.cos(angle) * (r * 0.42);
      final by = center.dy + math.sin(angle) * (r * 0.42);
      canvas.drawCircle(Offset(bx, by), r * 0.25, bladePaint);
    }
    canvas.drawCircle(center, r * 0.2, Paint()..color = const Color(0xFF1E222B));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SpotifyLogoPainter extends CustomPainter {
  const _SpotifyLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    canvas.drawCircle(center, r, Paint()..color = const Color(0xFF1DB954));
    final arcPaint = Paint()
      ..color = const Color(0xFF0E0F12)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      arcPaint.strokeWidth = 2.6 - i * 0.35;
      final rad = r * (0.72 - i * 0.17);
      final rect = Rect.fromCircle(
        center: Offset(center.dx, center.dy + r * 0.22),
        radius: rad,
      );
      canvas.drawArc(rect, -2.2, 1.25, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DiscordLogoPainter extends CustomPainter {
  const _DiscordLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.drawRRect(rect, Paint()..color = const Color(0xFF5865F2));
    final cx = size.width / 2;
    final cy = size.height / 2;
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: 22, height: 15),
      const Radius.circular(6),
    );
    canvas.drawRRect(body, Paint()..color = Colors.white);
    final eyePaint = Paint()..color = const Color(0xFF5865F2);
    canvas.drawCircle(Offset(cx - 4.2, cy), 2.3, eyePaint);
    canvas.drawCircle(Offset(cx + 4.2, cy), 2.3, eyePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
