import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/deck_models.dart';
import '../services/deck_connection_service.dart';
import '../services/deck_storage_service.dart';
import '../theme/deck_theme.dart';
import '../widgets/deck_grid.dart';
import '../widgets/deck_sheets.dart';

class StreamDeskHome extends StatefulWidget {
  const StreamDeskHome({
    super.key,
    this.autoDiscoverOnLaunch = true,
  });

  final bool autoDiscoverOnLaunch;

  @override
  State<StreamDeskHome> createState() => _StreamDeskHomeState();
}

class _StreamDeskHomeState extends State<StreamDeskHome>
    with WidgetsBindingObserver {
  final _connection = DeckConnectionService();
  final _storage = DeckStorageService();
  final _ipController = TextEditingController();
  final _pinController = TextEditingController();
  late final PageController _pageController;

  StreamTelemetry _telemetry = const StreamTelemetry();
  List<DeckPage> _pages = [
    const DeckPage(
      id: 'home',
      name: 'Home',
      icon: LucideIcons.home,
      accentColor: DeckTheme.obsCyan,
      items: [],
    ),
  ];
  int _currentPageIndex = 0;
  bool _isEditMode = false;

  List<DiscoveredHost> _discovered = const [];
  bool _scanning = false;
  bool _connecting = false;
  String? _errorText;
  String? _hudMessage;
  Color _hudColor = DeckTheme.obsCyan;

  StreamSubscription<bool>? _statusSub;
  StreamSubscription<Map<String, dynamic>>? _telemetrySub;
  StreamSubscription<List<Map<String, dynamic>>>? _layoutSub;
  StreamSubscription<String>? _ackSub;
  Timer? _hudTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
    _loadSavedPages();

    _statusSub = _connection.statusStream.listen((connected) {
      if (!mounted) return;
      setState(() {
        _telemetry = _telemetry.copyWith(isConnected: connected);
      });
    });

    _telemetrySub = _connection.telemetryStream.listen((data) {
      if (!mounted) return;
      setState(() {
        _telemetry = _telemetry.copyWith(
          isConnected: _connection.isConnected,
          hostName: data['hostName']?.toString() ?? _telemetry.hostName,
          cpuPercent:
              (data['cpuPercent'] as num?)?.round() ?? _telemetry.cpuPercent,
          gpuPercent:
              (data['gpuPercent'] as num?)?.round() ?? _telemetry.gpuPercent,
          fps: (data['fps'] as num?)?.toDouble() ?? _telemetry.fps,
        );
      });
    });

    _ackSub = _connection.ackStream.listen((_) {
      // Keep app launches silent without bottom toast clutter
    });

    _layoutSub = _connection.layoutStream.listen((rawKeys) {
      if (!mounted) return;
      final mapped = rawKeys.map(_mapSyncedKey).toList();
      setState(() {
        _pages[0] = _pages[0].copyWith(items: mapped);
      });
      _storage.savePages(_pages);
    });

    if (widget.autoDiscoverOnLaunch) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scanWifi(showPopupImmediately: false));
    }
  }

  Future<void> _loadSavedPages() async {
    final saved = await _storage.loadPages();
    if (!mounted || saved == null || saved.isEmpty) return;
    setState(() {
      _pages = saved;
      _currentPageIndex = _currentPageIndex.clamp(0, _pages.length - 1);
    });
  }

  Uint8List? _decodeIconData(String? dataUri) {
    if (dataUri == null || dataUri.isEmpty) return null;
    try {
      final comma = dataUri.indexOf(',');
      final b64 = comma != -1 ? dataUri.substring(comma + 1) : dataUri;
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  DeckButtonItem _mapSyncedKey(Map<String, dynamic> k) {
    final id = k['id']?.toString() ?? 'key';
    final title = k['title']?.toString() ?? 'Action';
    final kind = k['kind']?.toString() ?? 'button';
    final iconName = k['icon']?.toString() ?? 'auto';
    final iconBytes = _decodeIconData(k['iconData']?.toString());
    final target = k['target']?.toString() ?? '';
    final hex = (k['accent']?.toString() ?? '#3b82f6').replaceFirst('#', '');
    final color = Color(int.tryParse('FF$hex', radix: 16) ?? 0xFF3B82F6);

    final type = switch (kind) {
      'knob' => DeckItemType.knob,
      'slider' => DeckItemType.slider,
      'counter' => DeckItemType.counter,
      _ => DeckItemType.button,
    };

    return DeckButtonItem(
      id: id,
      title: title,
      icon: _iconFor(id, iconName, target, type),
      iconName: iconName == 'auto' ? _inferIconName(id, target) : iconName,
      iconBytes: iconBytes,
      accentColor: color,
      type: type,
      actionTarget: target,
      value: (k['value'] as num?)?.toDouble() ?? 0.75,
      isActive: true,
      colSpan: 1,
      rowSpan: 1,
    );
  }

  String _inferIconName(String id, String target) {
    final lower = '${id.toLowerCase()} ${target.toLowerCase()}';
    if (lower.contains('youtube')) return 'youtube';
    if (lower.contains('chrome')) return 'chrome';
    if (lower.contains('obs')) return 'obs';
    if (lower.contains('spotify')) return 'spotify';
    if (lower.contains('discord')) return 'discord';
    return 'auto';
  }

  IconData _iconFor(
    String id,
    String iconName,
    String target,
    DeckItemType type,
  ) {
    switch (iconName) {
      case 'youtube':
        return Icons.play_circle_filled_rounded;
      case 'chrome':
      case 'globe':
        return Icons.public_rounded;
      case 'obs':
        return Icons.videocam_rounded;
      case 'discord':
        return Icons.forum_rounded;
      case 'spotify':
        return Icons.music_note_rounded;
      case 'mic':
        return Icons.mic_rounded;
      case 'volume':
        return Icons.volume_up_rounded;
      case 'play':
        return Icons.play_arrow_rounded;
      case 'next':
        return Icons.skip_next_rounded;
      case 'camera':
        return Icons.camera_alt_rounded;
      case 'gamepad':
        return Icons.sports_esports_rounded;
      case 'terminal':
        return Icons.terminal_rounded;
    }

    if (type == DeckItemType.knob) return Icons.volume_up_rounded;
    final lowerTarget = target.toLowerCase();
    if (lowerTarget.contains('volumeup')) return Icons.volume_up_rounded;
    if (lowerTarget.contains('volumedown')) return Icons.volume_down_rounded;
    if (id.contains('youtube') || lowerTarget.contains('youtube')) {
      return Icons.play_circle_filled_rounded;
    }
    if (id.contains('chrome') || lowerTarget.contains('chrome')) {
      return Icons.public_rounded;
    }
    if (id == 'go_live') return Icons.podcasts_rounded;
    if (id == 'record') return Icons.fiber_manual_record_rounded;
    if (id == 'mic_mute') return Icons.mic_rounded;
    if (id == 'media_play' || target.contains('PlayPause')) {
      return Icons.play_arrow_rounded;
    }
    if (id == 'media_next' || target.contains('NextTrack')) {
      return Icons.skip_next_rounded;
    }
    if (target.contains('PreviousTrack')) return Icons.skip_previous_rounded;
    if (id == 'app_obs' || lowerTarget.contains('obs')) {
      return Icons.videocam_rounded;
    }
    if (id == 'app_discord' || lowerTarget.contains('discord')) {
      return Icons.forum_rounded;
    }
    if (id.contains('spotify') || lowerTarget.contains('spotify')) {
      return Icons.music_note_rounded;
    }
    if (id.contains('screenshot') || target.contains('PRTSC')) {
      return Icons.camera_alt_rounded;
    }
    if (id.startsWith('sfx_') || target.startsWith('SFX:')) {
      return Icons.campaign_rounded;
    }
    if (target.startsWith('App:')) return Icons.apps_rounded;
    if (target.startsWith('Hotkey:')) return Icons.keyboard_rounded;
    return Icons.bolt_rounded;
  }

  Future<void> _scanWifi({bool showPopupImmediately = true}) async {
    if (showPopupImmediately) {
      await _showScanAndDevicesPopup();
      return;
    }

    setState(() {
      _scanning = true;
      _errorText = null;
    });
    final found = await _connection.discoverHosts();
    if (!mounted) return;
    setState(() {
      _discovered = found;
      _scanning = false;
      if (found.isNotEmpty && _ipController.text.trim().isEmpty) {
        _ipController.text = found.first.address;
      }
    });
    if (found.isNotEmpty && !_connection.isConnected) {
      await _showScanAndDevicesPopup(preloadedHosts: found);
    }
  }

  Future<void> _showScanAndDevicesPopup({
    List<DiscoveredHost>? preloadedHosts,
  }) async {
    var hosts = preloadedHosts ?? <DiscoveredHost>[];
    var isScanning = preloadedHosts == null;
    var started = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> doScan() async {
              setDialogState(() => isScanning = true);
              final results = await _connection.discoverHosts();
              if (!ctx.mounted) return;
              setDialogState(() {
                hosts = results;
                isScanning = false;
              });
              if (mounted) {
                setState(() {
                  _discovered = results;
                  if (results.isNotEmpty && _ipController.text.trim().isEmpty) {
                    _ipController.text = results.first.address;
                  }
                });
              }
            }

            if (!started) {
              started = true;
              if (isScanning) {
                Future.microtask(doScan);
              }
            }

            return AlertDialog(
              backgroundColor: DeckTheme.surfaceElevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: DeckTheme.keycapBorder),
              ),
              title: Row(
                children: [
                  const Icon(LucideIcons.radar,
                      color: DeckTheme.obsCyan, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    isScanning ? 'Scanning Wi-Fi / Hotspot...' : 'Devices Found',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              content: SizedBox(
                width: 360,
                child: isScanning
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: DeckTheme.obsCyan),
                            SizedBox(height: 12),
                            Text(
                              'Looking for Stream Desk Desktop on Wi-Fi & Hotspot...',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: DeckTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : hosts.isEmpty
                        ? const Text(
                            'No Desktop found yet.\n\nMake sure:\n1. Stream Desk Desktop app is open on your laptop.\n2. Click "Allow Port 8765 in Windows Firewall" in Desktop Overview (or enter the ws:// IP shown on Desktop).',
                            style: TextStyle(
                              fontSize: 12,
                              color: DeckTheme.textSecondary,
                              height: 1.4,
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final host in hosts)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    dense: true,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: const BorderSide(
                                          color: DeckTheme.keycapBorder),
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
                                      'CONNECT',
                                      style: TextStyle(
                                        color: DeckTheme.obsCyan,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                      ),
                                    ),
                                    onTap: () {
                                      setState(() {
                                        _ipController.text = host.address;
                                        _errorText = null;
                                      });
                                      Navigator.pop(ctx);
                                    },
                                  ),
                                ),
                            ],
                          ),
              ),
              actions: [
                if (!isScanning)
                  TextButton.icon(
                    onPressed: doScan,
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: const Text('Rescan'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _connect() async {
    final ip = _ipController.text.trim();
    final pin = _pinController.text.trim();
    if (ip.isEmpty) {
      setState(() => _errorText = 'Scan Wi-Fi or enter PC IP:8765');
      return;
    }
    setState(() {
      _connecting = true;
      _errorText = null;
    });
    final res = await _connection.connectAndAuthenticate(hostIp: ip, pin: pin);
    if (!mounted) return;
    setState(() {
      _connecting = false;
      if (!res.ok) {
        _errorText = res.message ?? 'Pairing failed';
      } else {
        _telemetry = _telemetry.copyWith(
          isConnected: true,
          hostName: res.hostName ?? 'PC',
          hostIp: ip,
          pairingCode: pin,
        );
      }
    });
  }

  void _showHud(String message, {Color color = DeckTheme.obsCyan}) {
    _hudTimer?.cancel();
    setState(() {
      _hudMessage = message;
      _hudColor = color;
    });
    _hudTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _hudMessage = null);
    });
  }

  void _handleItemTap(int pageIndex, DeckButtonItem item) {
    setState(() {
      final page = _pages[pageIndex];
      final updated = page.items.map((existing) {
        if (existing.id != item.id) return existing;
        return existing.copyWith(isActive: !existing.isActive);
      }).toList();
      _pages[pageIndex] = page.copyWith(items: updated);
    });

    _connection.sendAction(
      id: item.id,
      title: item.title,
      target: item.actionTarget,
      active: !item.isActive,
    );
  }

  void _handleValueChanged(int pageIndex, DeckButtonItem item, double value) {
    setState(() {
      final page = _pages[pageIndex];
      final updated = page.items
          .map((e) => e.id == item.id ? e.copyWith(value: value) : e)
          .toList();
      _pages[pageIndex] = page.copyWith(items: updated);
    });
    _connection.sendAction(
      id: item.id,
      title: item.title,
      target: item.actionTarget,
      value: value,
    );
  }

  void _handleReorder(int pageIndex, int fromIndex, int toIndex) {
    setState(() {
      final page = _pages[pageIndex];
      final items = List<DeckButtonItem>.from(page.items);
      final moved = items.removeAt(fromIndex);
      items.insert(toIndex, moved);
      _pages[pageIndex] = page.copyWith(items: items);
    });
    _storage.savePages(_pages);
  }

  void _moveItem(int pageIndex, DeckButtonItem item, int delta) {
    setState(() {
      final page = _pages[pageIndex];
      final items = List<DeckButtonItem>.from(page.items);
      final idx = items.indexWhere((e) => e.id == item.id);
      if (idx == -1) return;
      final nextIdx = (idx + delta).clamp(0, items.length - 1);
      if (nextIdx == idx) return;
      final moved = items.removeAt(idx);
      items.insert(nextIdx, moved);
      _pages[pageIndex] = page.copyWith(items: items);
    });
    _storage.savePages(_pages);
  }

  void _openKeyEditor(int pageIndex, DeckButtonItem? existing) {
    final items = _pages[pageIndex].items;
    final idx = existing == null
        ? -1
        : items.indexWhere((e) => e.id == existing.id);

    showButtonEditorSheet(
      context: context,
      existing: existing,
      onMoveLeft: idx > 0 ? () => _moveItem(pageIndex, existing!, -1) : null,
      onMoveRight: idx != -1 && idx < items.length - 1
          ? () => _moveItem(pageIndex, existing!, 1)
          : null,
      onSave: (saved) {
        setState(() {
          final page = _pages[pageIndex];
          final nextItems = List<DeckButtonItem>.from(page.items);
          if (existing == null) {
            nextItems.add(saved);
          } else {
            final replaceIdx = nextItems.indexWhere((e) => e.id == existing.id);
            if (replaceIdx != -1) nextItems[replaceIdx] = saved;
          }
          _pages[pageIndex] = page.copyWith(items: nextItems);
        });
        _storage.savePages(_pages);
        _showHud(
          existing == null ? 'Added ${saved.title}' : 'Updated ${saved.title}',
          color: saved.accentColor,
        );
      },
      onDelete: existing == null
          ? null
          : () {
              setState(() {
                final page = _pages[pageIndex];
                final nextItems =
                    page.items.where((e) => e.id != existing.id).toList();
                _pages[pageIndex] = page.copyWith(items: nextItems);
              });
              _storage.savePages(_pages);
              _showHud('Deleted ${existing.title}', color: DeckTheme.liveRed);
            },
    );
  }

  void _openPageManager({DeckPage? existing, int? index}) {
    showPageManagerSheet(
      context: context,
      existing: existing,
      canDelete: _pages.length > 1,
      onSave: (saved) {
        setState(() {
          if (existing == null || index == null) {
            _pages.add(saved);
            _currentPageIndex = _pages.length - 1;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_pageController.hasClients) {
                _pageController.animateToPage(
                  _currentPageIndex,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                );
              }
            });
          } else {
            _pages[index] = saved;
          }
        });
        _storage.savePages(_pages);
        _showHud(
          existing == null ? 'Added ${saved.name}' : 'Updated ${saved.name}',
          color: saved.accentColor,
        );
      },
      onDelete: existing == null || index == null
          ? null
          : () {
              setState(() {
                _pages.removeAt(index);
                _currentPageIndex =
                    _currentPageIndex.clamp(0, _pages.length - 1);
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(_currentPageIndex);
                }
              });
              _storage.savePages(_pages);
              _showHud('Deleted ${existing.name}', color: DeckTheme.liveRed);
            },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WakelockPlus.enable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hudTimer?.cancel();
    _statusSub?.cancel();
    _telemetrySub?.cancel();
    _layoutSub?.cancel();
    _ackSub?.cancel();
    _ipController.dispose();
    _pinController.dispose();
    _pageController.dispose();
    _connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Paired: pure fullscreen landscape home + horizontal swipe pages (no header, no bottom bar)
    if (_connection.isConnected) {
      final currentPage = _pages[_currentPageIndex];
      return Scaffold(
        backgroundColor: DeckTheme.chassisBg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.2, -0.35),
              radius: 1.25,
              colors: [
                Color(0xFF232734),
                Color(0xFF1A1D26),
                Color(0xFF12141B),
              ],
            ),
          ),
          child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: _isEditMode
              ? null
              : () async {
                  final shouldDisconnect = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: DeckTheme.surfaceElevated,
                      title: Text('Connected to ${_telemetry.hostName}'),
                      content:
                          const Text('Disconnect and return to pairing screen?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Disconnect'),
                        ),
                      ],
                    ),
                  );
                  if (shouldDisconnect == true) {
                    await _connection.disconnect();
                  }
                },
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (idx) {
                  HapticFeedback.selectionClick();
                  setState(() => _currentPageIndex = idx);
                },
                itemBuilder: (context, pageIdx) {
                  final page = _pages[pageIdx];
                  return DeckGrid(
                    items: page.items,
                    telemetry: _telemetry,
                    isEditMode: _isEditMode,
                    isLocked: false,
                    onItemTap: (item) => _handleItemTap(pageIdx, item),
                    onItemEdit: (item) => _openKeyEditor(pageIdx, item),
                    onReorder: (from, to) => _handleReorder(pageIdx, from, to),
                    onSliderChanged: (item, val) =>
                        _handleValueChanged(pageIdx, item, val),
                    onCounterChanged: (_, __) {},
                  );
                },
              ),

              // Minimal top-right Edit controls (no header)
              Positioned(
                top: 10,
                right: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isEditMode) ...[
                      _MiniPillButton(
                        icon: LucideIcons.plus,
                        label: 'Key',
                        color: DeckTheme.activeGreen,
                        onTap: () => _openKeyEditor(_currentPageIndex, null),
                      ),
                      const SizedBox(width: 6),
                      _MiniPillButton(
                        icon: LucideIcons.filePlus,
                        label: 'Page',
                        color: DeckTheme.obsCyan,
                        onTap: () => _openPageManager(),
                      ),
                      const SizedBox(width: 6),
                      _MiniPillButton(
                        icon: LucideIcons.pencil,
                        label: currentPage.name,
                        color: DeckTheme.warnAmber,
                        onTap: () => _openPageManager(
                          existing: currentPage,
                          index: _currentPageIndex,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _isEditMode = !_isEditMode);
                        if (_isEditMode) {
                          _showHud(
                            'Tap key to edit • Hold & drag to move',
                            color: DeckTheme.creatorPurple,
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: DeckTheme.neuRaised(
                          radius: 15,
                          blur: 8,
                          offset: 3,
                          borderColor: _isEditMode
                              ? DeckTheme.creatorPurple
                              : null,
                        ),
                        child: Icon(
                          _isEditMode
                              ? LucideIcons.check
                              : LucideIcons.slidersHorizontal,
                          size: 13,
                          color: _isEditMode
                              ? DeckTheme.creatorPurple
                              : DeckTheme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Subtle page dots when multiple pages exist
              if (_pages.length > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _currentPageIndex ? 14 : 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: i == _currentPageIndex
                                  ? _pages[i].accentColor
                                  : DeckTheme.keycapBorder,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              if (_hudMessage != null)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 12,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color:
                              DeckTheme.surfaceElevated.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _hudColor.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          _hudMessage!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: DeckTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        ),
      );
    }

    // Unpaired: clean landscape Connect-with-Code screen
    return Scaffold(
      backgroundColor: DeckTheme.chassisBg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.2, -0.35),
            radius: 1.25,
            colors: [
              Color(0xFF232734),
              Color(0xFF1A1D26),
              Color(0xFF12141B),
            ],
          ),
        ),
        child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: DeckTheme.neuRaised(radius: 20, blur: 18, offset: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.wifi,
                          color: DeckTheme.obsCyan, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Connect Stream Deck',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: DeckTheme.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _scanning ? null : () => _scanWifi(),
                        icon: const Icon(LucideIcons.radar, size: 15),
                        label: Text(_scanning ? 'Scanning...' : 'Scan Wi-Fi'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _ipController.text = '127.0.0.1:8765';
                            _errorText = null;
                          });
                        },
                        icon: const Icon(LucideIcons.usb, size: 15),
                        label: const Text('USB'),
                      ),
                    ],
                  ),
                  if (_discovered.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final h in _discovered)
                          ChoiceChip(
                            label: Text('${h.hostName} (${h.address})'),
                            selected: _ipController.text.trim() == h.address,
                            onSelected: (_) {
                              setState(() => _ipController.text = h.address);
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _ipController,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'PC Address (IP:8765)',
                            filled: true,
                            fillColor: DeckTheme.keycapBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _pinController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2,
                          ),
                          decoration: InputDecoration(
                            labelText: '6-Digit Code',
                            filled: true,
                            fillColor: DeckTheme.keycapBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _errorText!,
                      style: const TextStyle(
                        color: DeckTheme.liveRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _connecting ? null : _connect,
                      style: FilledButton.styleFrom(
                        backgroundColor: DeckTheme.obsCyan,
                        foregroundColor: DeckTheme.chassisBg,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        _connecting ? 'Connecting...' : 'Pair & Sync Deck',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _MiniPillButton extends StatelessWidget {
  const _MiniPillButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: DeckTheme.neuRaised(
          radius: 16,
          blur: 8,
          offset: 3,
          borderColor: color.withValues(alpha: 0.55),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
