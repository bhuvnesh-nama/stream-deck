import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/deck_models.dart';
import '../theme/deck_theme.dart';

class DeckStatusBar extends StatelessWidget {
  const DeckStatusBar({
    super.key,
    required this.telemetry,
    required this.isLocked,
    required this.isEditMode,
    required this.onConnectionTap,
    required this.onToggleLock,
    required this.onToggleEditMode,
    required this.onAddButtonTap,
  });

  final StreamTelemetry telemetry;
  final bool isLocked;
  final bool isEditMode;
  final VoidCallback onConnectionTap;
  final VoidCallback onToggleLock;
  final VoidCallback onToggleEditMode;
  final VoidCallback onAddButtonTap;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 400;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: DeckTheme.surfaceElevated,
        border: Border(
          bottom: BorderSide(color: DeckTheme.divider, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Connection / Host pill
          InkWell(
            onTap: onConnectionTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: DeckTheme.keycapBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: telemetry.isConnected
                      ? DeckTheme.activeGreen.withValues(alpha: 0.45)
                      : DeckTheme.warnAmber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: telemetry.isConnected
                          ? DeckTheme.activeGreen
                          : DeckTheme.warnAmber,
                      boxShadow: [
                        BoxShadow(
                          color: (telemetry.isConnected
                                  ? DeckTheme.activeGreen
                                  : DeckTheme.warnAmber)
                              .withValues(alpha: 0.6),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    telemetry.isConnected ? telemetry.hostName : 'OFFLINE',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: DeckTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Live Broadcast Telemetry Pill
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (telemetry.isLive)
                    _StatusChip(
                      label: 'LIVE ${telemetry.formattedUptime}',
                      color: DeckTheme.liveRed,
                      leadingDot: true,
                    )
                  else
                    const _StatusChip(
                      label: 'STANDBY',
                      color: DeckTheme.textMuted,
                    ),
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    _StatusChip(
                      icon: LucideIcons.eye,
                      label: _formatViewers(telemetry.viewers),
                      color: DeckTheme.obsCyan,
                    ),
                  ],
                  const SizedBox(width: 6),
                  _StatusChip(
                    icon: LucideIcons.gauge,
                    label: '${telemetry.bitrateKbps}k',
                    color: DeckTheme.activeGreen,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 6),

          // Add Button (visible in edit mode)
          if (isEditMode)
            _ToolbarIconButton(
              icon: LucideIcons.plus,
              tooltip: 'Add Key',
              isActive: true,
              activeColor: DeckTheme.obsCyan,
              onTap: onAddButtonTap,
            ),

          if (isEditMode) const SizedBox(width: 6),

          // Edit Layout Toggle
          _ToolbarIconButton(
            icon: isEditMode ? LucideIcons.check : LucideIcons.slidersHorizontal,
            tooltip: isEditMode ? 'Done Editing' : 'Customize Deck',
            isActive: isEditMode,
            activeColor: DeckTheme.creatorPurple,
            onTap: onToggleEditMode,
          ),

          const SizedBox(width: 6),

          // Accidental Touch Lock Toggle
          _ToolbarIconButton(
            icon: isLocked ? LucideIcons.lock : LucideIcons.lockOpen,
            tooltip: isLocked ? 'Unlock Deck' : 'Lock Deck',
            isActive: isLocked,
            activeColor: DeckTheme.warnAmber,
            onTap: onToggleLock,
          ),
        ],
      ),
    );
  }

  static String _formatViewers(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    this.icon,
    this.leadingDot = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool leadingDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.isActive,
    required this.activeColor,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool isActive;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isActive
                ? activeColor.withValues(alpha: 0.2)
                : DeckTheme.keycapBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? activeColor : DeckTheme.keycapBorder,
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isActive ? activeColor : DeckTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

