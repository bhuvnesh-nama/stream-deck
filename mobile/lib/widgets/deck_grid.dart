import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/deck_models.dart';
import 'deck_keycap.dart';

/// Non-scrolling landscape page grid with drag-and-drop reordering in Edit Mode.
class DeckGrid extends StatelessWidget {
  const DeckGrid({
    super.key,
    required this.items,
    required this.telemetry,
    required this.isEditMode,
    required this.isLocked,
    required this.onItemTap,
    required this.onItemEdit,
    required this.onReorder,
    required this.onSliderChanged,
    required this.onCounterChanged,
  });

  final List<DeckButtonItem> items;
  final StreamTelemetry telemetry;
  final bool isEditMode;
  final bool isLocked;
  final ValueChanged<DeckButtonItem> onItemTap;
  final ValueChanged<DeckButtonItem> onItemEdit;
  final void Function(int fromIndex, int toIndex) onReorder;
  final void Function(DeckButtonItem item, double value) onSliderChanged;
  final void Function(DeckButtonItem item, int value) onCounterChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        const columns = 5;
        const rows = 2;

        const horizontalPadding = 32.0;
        const verticalPadding = 26.0;
        const colSpacing = 20.0;
        const rowSpacing = 18.0;

        final cellWidth =
            (width - (horizontalPadding * 2) - (colSpacing * (columns - 1))) /
                columns;
        final cellHeight =
            (height - (verticalPadding * 2) - (rowSpacing * (rows - 1))) /
                rows;

        if (items.isEmpty) {
          return const Center(
            child: Text(
              'Empty Page — Edit on Desktop or drag keys here',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: colSpacing,
              mainAxisSpacing: rowSpacing,
              childAspectRatio: (cellWidth / cellHeight).clamp(0.6, 2.0),
            ),
            itemCount: items.length,
            itemBuilder: (context, idx) {
              final item = items[idx];
              final keycap = DeckKeycap(
                key: ValueKey(item.id),
                item: item,
                telemetry: telemetry,
                isEditMode: isEditMode,
                isLocked: isLocked,
                onTap: () => onItemTap(item),
                onEditTap: () => onItemEdit(item),
                onSliderChanged: (v) => onSliderChanged(item, v),
                onCounterChanged: (v) => onCounterChanged(item, v),
              );

              if (!isEditMode) return keycap;

              return DragTarget<int>(
                onWillAcceptWithDetails: (details) => details.data != idx,
                onAcceptWithDetails: (details) {
                  HapticFeedback.mediumImpact();
                  onReorder(details.data, idx);
                },
                builder: (context, candidateData, rejectedData) {
                  final hovered = candidateData.isNotEmpty;
                  return LongPressDraggable<int>(
                    data: idx,
                    delay: const Duration(milliseconds: 180),
                    onDragStarted: () => HapticFeedback.heavyImpact(),
                    feedback: Material(
                      color: Colors.transparent,
                      child: SizedBox(
                        width: cellWidth,
                        height: cellHeight,
                        child: Opacity(opacity: 0.9, child: keycap),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: 0.25, child: keycap),
                    child: AnimatedScale(
                      scale: hovered ? 1.08 : 1.0,
                      duration: const Duration(milliseconds: 120),
                      child: keycap,
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
