import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/deck_models.dart';
import '../services/deck_connection_service.dart';
import '../theme/deck_theme.dart';
import 'deck_keycap.dart';

const List<IconData> _availableIcons = [
  Icons.volume_up_rounded,
  Icons.volume_down_rounded,
  Icons.volume_off_rounded,
  Icons.mic_rounded,
  Icons.mic_off_rounded,
  Icons.headphones_rounded,
  Icons.play_arrow_rounded,
  Icons.play_circle_filled_rounded,
  Icons.skip_next_rounded,
  Icons.skip_previous_rounded,
  Icons.podcasts_rounded,
  Icons.fiber_manual_record_rounded,
  Icons.videocam_rounded,
  Icons.public_rounded,
  Icons.music_note_rounded,
  Icons.forum_rounded,
  Icons.sports_esports_rounded,
  Icons.camera_alt_rounded,
  Icons.terminal_rounded,
  Icons.bolt_rounded,
  Icons.wb_sunny_rounded,
  Icons.layers_rounded,
  Icons.apps_rounded,
  Icons.campaign_rounded,
];

class _ActionPreset {
  const _ActionPreset({
    required this.label,
    required this.target,
    required this.icon,
    required this.color,
    this.type = DeckItemType.button,
  });

  final String label;
  final String target;
  final IconData icon;
  final Color color;
  final DeckItemType type;
}

const List<_ActionPreset> _actionPresets = [
  _ActionPreset(
    label: 'Vol Up',
    target: 'Audio: VolumeUp',
    icon: Icons.volume_up_rounded,
    color: DeckTheme.activeGreen,
  ),
  _ActionPreset(
    label: 'Vol Down',
    target: 'Audio: VolumeDown',
    icon: Icons.volume_down_rounded,
    color: DeckTheme.obsCyan,
  ),
  _ActionPreset(
    label: 'Vol Knob',
    target: 'Audio: Master',
    icon: Icons.volume_up_rounded,
    color: DeckTheme.obsCyan,
    type: DeckItemType.knob,
  ),
  _ActionPreset(
    label: 'Mute',
    target: 'Audio: MuteAll',
    icon: Icons.volume_off_rounded,
    color: DeckTheme.liveRed,
  ),
  _ActionPreset(
    label: 'Play/Pause',
    target: 'Media: PlayPause',
    icon: Icons.play_arrow_rounded,
    color: DeckTheme.activeGreen,
  ),
  _ActionPreset(
    label: 'Next',
    target: 'Media: NextTrack',
    icon: Icons.skip_next_rounded,
    color: DeckTheme.textPrimary,
  ),
  _ActionPreset(
    label: 'YouTube',
    target: 'App: https://youtube.com',
    icon: Icons.play_circle_filled_rounded,
    color: DeckTheme.liveRed,
  ),
  _ActionPreset(
    label: 'Chrome',
    target: 'App: chrome.exe',
    icon: Icons.public_rounded,
    color: DeckTheme.audioBlue,
  ),
  _ActionPreset(
    label: 'OBS',
    target: 'App: obs64.exe',
    icon: Icons.videocam_rounded,
    color: DeckTheme.obsCyan,
  ),
  _ActionPreset(
    label: 'Discord',
    target: 'App: Discord.exe',
    icon: Icons.forum_rounded,
    color: DeckTheme.creatorPurple,
  ),
  _ActionPreset(
    label: 'Spotify',
    target: 'App: spotify.exe',
    icon: Icons.music_note_rounded,
    color: DeckTheme.activeGreen,
  ),
  _ActionPreset(
    label: 'Screenshot',
    target: 'Hotkey: {PRTSC}',
    icon: Icons.camera_alt_rounded,
    color: DeckTheme.macroOrange,
  ),
];

Future<void> showConnectionSheet({
  required BuildContext context,
  required StreamTelemetry telemetry,
  required DeckConnectionService connection,
  List<DiscoveredHost> initialHosts = const [],
  required ValueChanged<StreamTelemetry> onUpdate,
}) {
  final ipController = TextEditingController(
    text: initialHosts.isNotEmpty
        ? initialHosts.first.address
        : telemetry.hostIp,
  );
  final pinController = TextEditingController(text: telemetry.pairingCode);
  var selectedHostName = initialHosts.isNotEmpty
      ? initialHosts.first.hostName
      : telemetry.hostName;
  var scanning = false;
  var connecting = false;
  var autoScanned = false;
  String? errorText;
  var discovered = List<DiscoveredHost>.from(initialHosts);

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> runScan() async {
            setModalState(() {
              scanning = true;
              errorText = null;
            });
            final results = await connection.discoverHosts();
            if (!ctx.mounted) return;
            setModalState(() {
              discovered = results;
              scanning = false;
              if (results.isNotEmpty && ipController.text.trim().isEmpty) {
                ipController.text = results.first.address;
                selectedHostName = results.first.hostName;
              }
            });
          }

          if (!autoScanned) {
            autoScanned = true;
            if (discovered.isEmpty) {
              Future.microtask(runScan);
            }
          }

          Future<void> attemptPair() async {
            final addr = ipController.text.trim();
            final pin = pinController.text.trim();
            if (addr.isEmpty) {
              setModalState(() => errorText = 'Select a PC or enter its IP:8765');
              return;
            }
            setModalState(() {
              connecting = true;
              errorText = null;
            });
            final res = await connection.connectAndAuthenticate(
              hostIp: addr,
              pin: pin,
            );
            if (!ctx.mounted) return;
            if (res.ok) {
              onUpdate(
                telemetry.copyWith(
                  isConnected: true,
                  hostName: res.hostName ?? selectedHostName,
                  hostIp: addr,
                  pairingCode: pin,
                ),
              );
              Navigator.pop(ctx);
            } else {
              setModalState(() {
                connecting = false;
                errorText = res.message ?? 'Pairing failed';
              });
            }
          }

          return SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DeckTheme.obsCyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.wifi,
                        color: DeckTheme.obsCyan,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Connect to Desktop',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: DeckTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Same Wi-Fi auto-discovery or USB cable + 6-digit code',
                            style: TextStyle(
                              fontSize: 12,
                              color: DeckTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Quick Connect: Same Wi-Fi Scan + USB Cable
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: scanning ? null : runScan,
                        style: FilledButton.styleFrom(
                          backgroundColor: DeckTheme.keycapBgTop,
                          foregroundColor: DeckTheme.obsCyan,
                          side: const BorderSide(color: DeckTheme.obsCyan),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: scanning
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: DeckTheme.obsCyan,
                                ),
                              )
                            : const Icon(LucideIcons.radar, size: 17),
                        label: Text(
                          scanning ? 'Scanning Wi-Fi...' : 'Scan Wi-Fi',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          setModalState(() {
                            ipController.text = '127.0.0.1:8765';
                            selectedHostName = 'USB-PC';
                            errorText = null;
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: DeckTheme.keycapBgTop,
                          foregroundColor: DeckTheme.activeGreen,
                          side: const BorderSide(color: DeckTheme.activeGreen),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(LucideIcons.usb, size: 17),
                        label: const Text(
                          'USB Cable',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (discovered.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const _SectionTitle('Found on Same Wi-Fi'),
                  const SizedBox(height: 6),
                  for (final host in discovered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: ipController.text.trim() == host.address
                                ? DeckTheme.obsCyan
                                : DeckTheme.keycapBorder,
                          ),
                        ),
                        tileColor: DeckTheme.keycapBg,
                        leading: const Icon(
                          LucideIcons.monitor,
                          color: DeckTheme.activeGreen,
                        ),
                        title: Text(
                          host.hostName,
                          style: const TextStyle(
                            color: DeckTheme.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          host.address,
                          style: const TextStyle(
                            color: DeckTheme.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        trailing: const Text(
                          'SELECTED',
                          style: TextStyle(
                            color: DeckTheme.obsCyan,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                        onTap: () {
                          setModalState(() {
                            ipController.text = host.address;
                            selectedHostName = host.hostName;
                            errorText = null;
                          });
                        },
                      ),
                    ),
                ],

                const SizedBox(height: 12),
                _SheetField(
                  label: '6-Digit Pairing Code (from Desktop App)',
                  controller: pinController,
                  icon: LucideIcons.keyRound,
                ),
                const SizedBox(height: 10),
                _SheetField(
                  label: 'PC Address (auto-filled or manual IP:8765)',
                  controller: ipController,
                  icon: LucideIcons.network,
                ),

                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: DeckTheme.liveRed.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: DeckTheme.liveRed.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      errorText!,
                      style: const TextStyle(
                        color: DeckTheme.liveRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                Row(
                  children: [
                    if (connection.isConnected) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await connection.disconnect();
                            if (!ctx.mounted) return;
                            onUpdate(
                              telemetry.copyWith(
                                isConnected: false,
                                hostName: 'Not Paired',
                              ),
                            );
                            Navigator.pop(ctx);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: DeckTheme.liveRed,
                            side: const BorderSide(color: DeckTheme.liveRed),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(LucideIcons.unlink),
                          label: const Text(
                            'Disconnect',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: connecting ? null : attemptPair,
                        style: FilledButton.styleFrom(
                          backgroundColor: DeckTheme.obsCyan,
                          foregroundColor: DeckTheme.chassisBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: connecting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: DeckTheme.chassisBg,
                                ),
                              )
                            : const Icon(LucideIcons.check),
                        label: Text(
                          connecting ? 'Pairing...' : 'Pair & Connect',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<void> showButtonEditorSheet({
  required BuildContext context,
  DeckButtonItem? existing,
  required ValueChanged<DeckButtonItem> onSave,
  VoidCallback? onDelete,
  VoidCallback? onMoveLeft,
  VoidCallback? onMoveRight,
}) {
  final titleCtrl = TextEditingController(text: existing?.title ?? 'New Action');
  final subCtrl = TextEditingController(text: existing?.subtitle ?? 'Custom');
  final badgeCtrl = TextEditingController(text: existing?.badgeText ?? '');
  final targetCtrl = TextEditingController(
    text: existing?.actionTarget ?? 'OBS: CustomAction',
  );

  var selectedIcon = existing?.icon ?? LucideIcons.zap;
  var selectedImageAsset = existing?.imageAsset;
  var selectedColor = existing?.accentColor ?? DeckTheme.obsCyan;
  var selectedType = existing?.type ?? DeckItemType.button;
  var selectedBehavior = existing?.behavior ?? DeckActionBehavior.toggle;
  var colSpan = existing?.colSpan ?? 1;
  var rowSpan = existing?.rowSpan ?? 1;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final previewItem = DeckButtonItem(
            id: existing?.id ?? 'preview',
            title: titleCtrl.text.trim().isEmpty ? 'Action' : titleCtrl.text.trim(),
            subtitle: subCtrl.text.trim(),
            badgeText: badgeCtrl.text.trim().isEmpty ? null : badgeCtrl.text.trim(),
            icon: selectedIcon,
            imageAsset: selectedImageAsset,
            accentColor: selectedColor,
            type: selectedType,
            behavior: selectedBehavior,
            isActive: true,
            value: existing?.value ?? 0.72,
            counterValue: existing?.counterValue ?? 0,
            colSpan: colSpan,
            rowSpan: rowSpan,
          );

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.55,
            maxChildSize: 0.94,
            builder: (_, scrollCtrl) {
              return SingleChildScrollView(
                controller: scrollCtrl,
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 14,
                  bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SheetHandle(),
                    const SizedBox(height: 12),

                    // Header + Move & Delete actions
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            existing == null ? 'Create Keycap' : 'Keycap Studio',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: DeckTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (onMoveLeft != null)
                          IconButton(
                            onPressed: () {
                              onMoveLeft();
                              Navigator.pop(ctx);
                            },
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: 'Move Left',
                            color: DeckTheme.textSecondary,
                          ),
                        if (onMoveRight != null)
                          IconButton(
                            onPressed: () {
                              onMoveRight();
                              Navigator.pop(ctx);
                            },
                            icon: const Icon(Icons.arrow_forward_rounded),
                            tooltip: 'Move Right',
                            color: DeckTheme.textSecondary,
                          ),
                        if (existing != null && onDelete != null)
                          IconButton(
                            onPressed: () {
                              onDelete();
                              Navigator.pop(ctx);
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: DeckTheme.liveRed,
                            ),
                            tooltip: 'Remove Keycap',
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Live Keycap Preview
                    Center(
                      child: SizedBox(
                        width: colSpan >= 2 ? 190 : 108,
                        height: rowSpan >= 2 ? 156 : 104,
                        child: DeckKeycap(
                          item: previewItem,
                          telemetry: const StreamTelemetry(),
                          isEditMode: false,
                          isLocked: true,
                          onTap: () {},
                          onEditTap: () {},
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Quick Presets (1-tap Volume Up, Volume Knob, Apps, Media)
                    const _SectionTitle('Quick Presets'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in _actionPresets)
                          ActionChip(
                            avatar: Icon(preset.icon,
                                size: 14, color: preset.color),
                            label: Text(
                              preset.label,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: DeckTheme.keycapBg,
                            side: const BorderSide(
                                color: DeckTheme.keycapBorder),
                            onPressed: () {
                              setModalState(() {
                                titleCtrl.text = preset.label;
                                targetCtrl.text = preset.target;
                                selectedIcon = preset.icon;
                                selectedColor = preset.color;
                                selectedType = preset.type;
                                selectedImageAsset = null;
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Control Type
                    const _SectionTitle('Control Type'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in const [
                          (DeckItemType.button, 'Button'),
                          (DeckItemType.knob, 'Volume Knob'),
                          (DeckItemType.slider, 'Fader Slider'),
                          (DeckItemType.counter, 'Counter'),
                          (DeckItemType.folder, 'Folder'),
                        ])
                          ChoiceChip(
                            label: Text(entry.$2),
                            selected: selectedType == entry.$1,
                            selectedColor: selectedColor.withValues(alpha: 0.25),
                            labelStyle: TextStyle(
                              color: selectedType == entry.$1
                                  ? selectedColor
                                  : DeckTheme.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (_) {
                              setModalState(() {
                                selectedType = entry.$1;
                                if (selectedType == DeckItemType.slider) {
                                  colSpan = 1;
                                  rowSpan = 2;
                                } else if (selectedType == DeckItemType.knob) {
                                  colSpan = 2;
                                  rowSpan = 2;
                                } else if (selectedType == DeckItemType.counter) {
                                  colSpan = 2;
                                  rowSpan = 1;
                                } else {
                                  colSpan = 1;
                                  rowSpan = 1;
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Tile Size / Span
                    const _SectionTitle('Tile Size'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final size in const [
                          (1, 1, '1×1'),
                          (2, 1, '2×1 Wide'),
                          (1, 2, '1×2 Tall'),
                          (2, 2, '2×2 Large'),
                        ])
                          ChoiceChip(
                            label: Text(size.$3),
                            selected: colSpan == size.$1 && rowSpan == size.$2,
                            selectedColor: selectedColor.withValues(alpha: 0.25),
                            labelStyle: TextStyle(
                              color: colSpan == size.$1 && rowSpan == size.$2
                                  ? selectedColor
                                  : DeckTheme.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (_) {
                              setModalState(() {
                                colSpan = size.$1;
                                rowSpan = size.$2;
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Fields
                    Row(
                      children: [
                        Expanded(
                          child: _SheetField(
                            label: 'Label',
                            controller: titleCtrl,
                            icon: Icons.title_rounded,
                            onChanged: (_) => setModalState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SheetField(
                            label: 'Badge (optional)',
                            controller: badgeCtrl,
                            icon: Icons.label_outline_rounded,
                            onChanged: (_) => setModalState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _SheetField(
                      label: 'Subtitle',
                      controller: subCtrl,
                      icon: Icons.short_text_rounded,
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 10),
                    _SheetField(
                      label: 'Action / Hotkey / Target',
                      controller: targetCtrl,
                      icon: Icons.terminal_rounded,
                    ),

                    if (selectedType == DeckItemType.button) ...[
                      const SizedBox(height: 14),
                      const _SectionTitle('Press Behavior'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final b in const [
                            (DeckActionBehavior.toggle, 'Toggle On/Off'),
                            (DeckActionBehavior.momentary, 'Momentary Trigger'),
                          ])
                            ChoiceChip(
                              label: Text(b.$2),
                              selected: selectedBehavior == b.$1,
                              selectedColor:
                                  selectedColor.withValues(alpha: 0.25),
                              labelStyle: TextStyle(
                                color: selectedBehavior == b.$1
                                    ? selectedColor
                                    : DeckTheme.textSecondary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                              onSelected: (_) {
                                setModalState(() => selectedBehavior = b.$1);
                              },
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 14),
                    const _SectionTitle('Accent LED Color'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final color in DeckTheme.presetAccents)
                          GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedColor = color),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selectedColor == color
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const _SectionTitle('Keycap Artwork (Optional Image)'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final art in const [
                          (null, 'Icon Only'),
                          ('assets/images/key_live.jpg', 'Broadcast'),
                          ('assets/images/key_gaming.jpg', 'Gaming'),
                        ])
                          ChoiceChip(
                            label: Text(art.$2),
                            selected: selectedImageAsset == art.$1,
                            selectedColor: selectedColor.withValues(alpha: 0.25),
                            labelStyle: TextStyle(
                              color: selectedImageAsset == art.$1
                                  ? selectedColor
                                  : DeckTheme.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (_) {
                              setModalState(() => selectedImageAsset = art.$1);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const _SectionTitle('Icon'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final icon in _availableIcons)
                          GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedIcon = icon),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: selectedIcon == icon
                                    ? selectedColor.withValues(alpha: 0.22)
                                    : DeckTheme.keycapBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selectedIcon == icon
                                      ? selectedColor
                                      : DeckTheme.keycapBorder,
                                ),
                              ),
                              child: Icon(
                                icon,
                                size: 20,
                                color: selectedIcon == icon
                                    ? selectedColor
                                    : DeckTheme.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          final badge = badgeCtrl.text.trim();
                          final updated = (existing ??
                                  DeckButtonItem(
                                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                                    title: titleCtrl.text.trim(),
                                    icon: selectedIcon,
                                    accentColor: selectedColor,
                                  ))
                              .copyWith(
                            title: titleCtrl.text.trim().isEmpty
                                ? 'Action'
                                : titleCtrl.text.trim(),
                            subtitle: subCtrl.text.trim(),
                            badgeText: badge.isEmpty ? null : badge,
                            clearBadge: badge.isEmpty,
                            actionTarget: targetCtrl.text.trim(),
                            icon: selectedIcon,
                            imageAsset: selectedImageAsset,
                            clearImageAsset: selectedImageAsset == null,
                            accentColor: selectedColor,
                            type: selectedType,
                            behavior: selectedBehavior,
                            colSpan: colSpan,
                            rowSpan: rowSpan,
                          );
                          onSave(updated);
                          Navigator.pop(ctx);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: selectedColor,
                          foregroundColor: DeckTheme.chassisBg,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          existing == null ? 'Add to Deck' : 'Save Changes',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

Future<void> showPageManagerSheet({
  required BuildContext context,
  DeckPage? existing,
  required bool canDelete,
  required ValueChanged<DeckPage> onSave,
  VoidCallback? onDelete,
}) {
  final nameCtrl = TextEditingController(text: existing?.name ?? 'Custom Page');
  var selectedIcon = existing?.icon ?? Icons.dashboard_customize_rounded;
  var selectedColor = existing?.accentColor ?? DeckTheme.obsCyan;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      existing == null ? 'New Deck Page' : 'Edit Page',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: DeckTheme.textPrimary,
                      ),
                    ),
                    if (existing != null && canDelete && onDelete != null)
                      IconButton(
                        onPressed: () {
                          onDelete();
                          Navigator.pop(ctx);
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: DeckTheme.liveRed,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _SheetField(
                  label: 'Page Name',
                  controller: nameCtrl,
                  icon: Icons.tab_rounded,
                ),
                const SizedBox(height: 14),
                const _SectionTitle('Accent Color'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final color in DeckTheme.presetAccents)
                      GestureDetector(
                        onTap: () => setModalState(() => selectedColor = color),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selectedColor == color
                                  ? Colors.white
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const _SectionTitle('Page Icon'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final icon in const [
                      LucideIcons.radio,
                      LucideIcons.slidersHorizontal,
                      LucideIcons.audioLines,
                      LucideIcons.sparkles,
                      LucideIcons.gamepad2,
                      LucideIcons.layoutGrid,
                      LucideIcons.video,
                      LucideIcons.terminal,
                    ])
                      GestureDetector(
                        onTap: () => setModalState(() => selectedIcon = icon),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: selectedIcon == icon
                                ? selectedColor.withValues(alpha: 0.22)
                                : DeckTheme.keycapBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selectedIcon == icon
                                  ? selectedColor
                                  : DeckTheme.keycapBorder,
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: 20,
                            color: selectedIcon == icon
                                ? selectedColor
                                : DeckTheme.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final page = (existing ??
                              DeckPage(
                                id: 'page_${DateTime.now().millisecondsSinceEpoch}',
                                name: nameCtrl.text.trim(),
                                icon: selectedIcon,
                                accentColor: selectedColor,
                                items: const [],
                              ))
                          .copyWith(
                        name: nameCtrl.text.trim().isEmpty
                            ? 'Page'
                            : nameCtrl.text.trim(),
                        icon: selectedIcon,
                        accentColor: selectedColor,
                      );
                      onSave(page);
                      Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: selectedColor,
                      foregroundColor: DeckTheme.chassisBg,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      existing == null ? 'Create Page' : 'Save Page',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: DeckTheme.keycapBorder,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: DeckTheme.textSecondary,
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  const _SheetField({
    required this.label,
    required this.controller,
    required this.icon,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final IconData icon;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(
        color: DeckTheme.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: DeckTheme.textSecondary, fontSize: 13),
        prefixIcon: Icon(icon, color: DeckTheme.textSecondary, size: 19),
        filled: true,
        fillColor: DeckTheme.keycapBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: DeckTheme.keycapBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: DeckTheme.obsCyan),
        ),
      ),
    );
  }
}
