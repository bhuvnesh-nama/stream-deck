import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/deck_theme.dart';

enum DeckItemType {
  button,
  knob,
  slider,
  counter,
  telemetry,
  folder,
}

enum DeckActionCategory {
  obs,
  audio,
  streaming,
  soundboard,
  macro,
  lighting,
  system,
}

enum DeckActionBehavior {
  toggle,
  momentary,
}

class DeckButtonItem {
  const DeckButtonItem({
    required this.id,
    required this.title,
    this.subtitle,
    required this.icon,
    this.iconName,
    this.iconBytes,
    this.imageAsset,
    required this.accentColor,
    this.type = DeckItemType.button,
    this.category = DeckActionCategory.obs,
    this.behavior = DeckActionBehavior.toggle,
    this.actionTarget,
    this.isActive = false,
    this.isPulsing = false,
    this.value = 0.75,
    this.counterValue = 0,
    this.badgeText,
    this.colSpan = 1,
    this.rowSpan = 1,
    this.folderItems = const [],
  });

  final String id;
  final String title;
  final String? subtitle;
  final IconData icon;
  final String? iconName;
  final Uint8List? iconBytes;
  final String? imageAsset;
  final Color accentColor;
  final DeckItemType type;
  final DeckActionCategory category;
  final DeckActionBehavior behavior;
  final String? actionTarget;
  final bool isActive;
  final bool isPulsing;
  final double value; // 0.0 to 1.0 for sliders & knobs
  final int counterValue;
  final String? badgeText;
  final int colSpan;
  final int rowSpan;
  final List<DeckButtonItem> folderItems;

  DeckButtonItem copyWith({
    String? id,
    String? title,
    String? subtitle,
    IconData? icon,
    String? iconName,
    Uint8List? iconBytes,
    String? imageAsset,
    bool clearImageAsset = false,
    Color? accentColor,
    DeckItemType? type,
    DeckActionCategory? category,
    DeckActionBehavior? behavior,
    String? actionTarget,
    bool? isActive,
    bool? isPulsing,
    double? value,
    int? counterValue,
    String? badgeText,
    bool clearBadge = false,
    int? colSpan,
    int? rowSpan,
    List<DeckButtonItem>? folderItems,
  }) {
    return DeckButtonItem(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      icon: icon ?? this.icon,
      iconName: iconName ?? this.iconName,
      iconBytes: iconBytes ?? this.iconBytes,
      imageAsset: clearImageAsset ? null : (imageAsset ?? this.imageAsset),
      accentColor: accentColor ?? this.accentColor,
      type: type ?? this.type,
      category: category ?? this.category,
      behavior: behavior ?? this.behavior,
      actionTarget: actionTarget ?? this.actionTarget,
      isActive: isActive ?? this.isActive,
      isPulsing: isPulsing ?? this.isPulsing,
      value: value ?? this.value,
      counterValue: counterValue ?? this.counterValue,
      badgeText: clearBadge ? null : (badgeText ?? this.badgeText),
      colSpan: colSpan ?? this.colSpan,
      rowSpan: rowSpan ?? this.rowSpan,
      folderItems: folderItems ?? this.folderItems,
    );
  }
}

class DeckPage {
  const DeckPage({
    required this.id,
    required this.name,
    required this.icon,
    this.iconName,
    this.iconBytes,
    this.imageAsset,
    required this.accentColor,
    required this.items,
  });

  final String id;
  final String name;
  final IconData icon;
  final String? iconName;
  final Uint8List? iconBytes;
  final String? imageAsset;
  final Color accentColor;
  final List<DeckButtonItem> items;

  DeckPage copyWith({
    String? id,
    String? name,
    IconData? icon,
    String? iconName,
    Uint8List? iconBytes,
    String? imageAsset,
    bool clearImageAsset = false,
    Color? accentColor,
    List<DeckButtonItem>? items,
  }) {
    return DeckPage(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      iconName: iconName ?? this.iconName,
      iconBytes: iconBytes ?? this.iconBytes,
      imageAsset: clearImageAsset ? null : (imageAsset ?? this.imageAsset),
      accentColor: accentColor ?? this.accentColor,
      items: items ?? this.items,
    );
  }
}

class StreamTelemetry {
  const StreamTelemetry({
    this.isConnected = false,
    this.hostName = 'Not Paired',
    this.hostIp = '',
    this.pairingCode = '',
    this.isLive = false,
    this.isRecording = false,
    this.uptimeSeconds = 0,
    this.viewers = 0,
    this.bitrateKbps = 0,
    this.cpuPercent = 0,
    this.gpuPercent = 0,
    this.fps = 0.0,
  });

  final bool isConnected;
  final String hostName;
  final String hostIp;
  final String pairingCode;
  final bool isLive;
  final bool isRecording;
  final int uptimeSeconds;
  final int viewers;
  final int bitrateKbps;
  final int cpuPercent;
  final int gpuPercent;
  final double fps;

  String get formattedUptime {
    final hours = (uptimeSeconds ~/ 3600).toString().padLeft(2, '0');
    final mins = ((uptimeSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (uptimeSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$mins:$secs';
  }

  StreamTelemetry copyWith({
    bool? isConnected,
    String? hostName,
    String? hostIp,
    String? pairingCode,
    bool? isLive,
    bool? isRecording,
    int? uptimeSeconds,
    int? viewers,
    int? bitrateKbps,
    int? cpuPercent,
    int? gpuPercent,
    double? fps,
  }) {
    return StreamTelemetry(
      isConnected: isConnected ?? this.isConnected,
      hostName: hostName ?? this.hostName,
      hostIp: hostIp ?? this.hostIp,
      pairingCode: pairingCode ?? this.pairingCode,
      isLive: isLive ?? this.isLive,
      isRecording: isRecording ?? this.isRecording,
      uptimeSeconds: uptimeSeconds ?? this.uptimeSeconds,
      viewers: viewers ?? this.viewers,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
      cpuPercent: cpuPercent ?? this.cpuPercent,
      gpuPercent: gpuPercent ?? this.gpuPercent,
      fps: fps ?? this.fps,
    );
  }
}

List<DeckPage> buildDefaultDeckPages() {
  return [
    DeckPage(
      id: 'broadcast',
      name: 'Broadcast',
      icon: LucideIcons.radio,
      accentColor: DeckTheme.liveRed,
      items: [
        const DeckButtonItem(
          id: 'go_live',
          title: 'GO LIVE',
          subtitle: 'Twitch + YT',
          icon: LucideIcons.radio,
          imageAsset: 'assets/images/key_live.jpg',
          accentColor: DeckTheme.liveRed,
          category: DeckActionCategory.streaming,
          actionTarget: 'OBS: StartStream',
          isActive: true,
          isPulsing: true,
          badgeText: 'ON AIR',
        ),
        const DeckButtonItem(
          id: 'record',
          title: 'Record',
          subtitle: 'MP4 • 60fps',
          icon: LucideIcons.disc,
          accentColor: DeckTheme.macroOrange,
          category: DeckActionCategory.obs,
          actionTarget: 'OBS: ToggleRecord',
          isActive: false,
        ),
        const DeckButtonItem(
          id: 'replay',
          title: 'Replay Clip',
          subtitle: 'Save 30s',
          icon: LucideIcons.rotateCcw,
          accentColor: DeckTheme.obsCyan,
          category: DeckActionCategory.obs,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'OBS: SaveReplayBuffer',
        ),
        const DeckButtonItem(
          id: 'mic_mute',
          title: 'Mic Mute',
          subtitle: 'Shure SM7B',
          icon: LucideIcons.mic,
          accentColor: DeckTheme.activeGreen,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Mic/Aux',
          isActive: true,
          badgeText: 'LIVE',
        ),
        const DeckButtonItem(
          id: 'scene_main',
          title: 'Gameplay',
          subtitle: 'Scene 1',
          icon: LucideIcons.gamepad2,
          imageAsset: 'assets/images/key_gaming.jpg',
          accentColor: DeckTheme.obsCyan,
          category: DeckActionCategory.obs,
          actionTarget: 'Scene: Gameplay',
          isActive: true,
        ),
        const DeckButtonItem(
          id: 'scene_chat',
          title: 'Just Chat',
          subtitle: 'Full Cam',
          icon: LucideIcons.video,
          accentColor: DeckTheme.creatorPurple,
          category: DeckActionCategory.obs,
          actionTarget: 'Scene: Just Chatting',
        ),
        const DeckButtonItem(
          id: 'scene_brb',
          title: 'BRB',
          subtitle: 'Lo-Fi Loop',
          icon: LucideIcons.coffee,
          accentColor: DeckTheme.warnAmber,
          category: DeckActionCategory.obs,
          actionTarget: 'Scene: BRB',
        ),
        const DeckButtonItem(
          id: 'scene_intro',
          title: 'Starting',
          subtitle: '5m Timer',
          icon: LucideIcons.timer,
          accentColor: DeckTheme.audioBlue,
          category: DeckActionCategory.obs,
          actionTarget: 'Scene: Starting Soon',
        ),
        const DeckButtonItem(
          id: 'telemetry_pc',
          title: 'System Telemetry',
          subtitle: 'OBS + Host',
          icon: LucideIcons.gauge,
          accentColor: DeckTheme.obsCyan,
          type: DeckItemType.telemetry,
          category: DeckActionCategory.system,
          colSpan: 2,
          rowSpan: 1,
        ),
        const DeckButtonItem(
          id: 'stream_marker',
          title: 'Marker',
          subtitle: 'Add Tag',
          icon: LucideIcons.bookmarkPlus,
          accentColor: DeckTheme.creatorPurple,
          category: DeckActionCategory.streaming,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Twitch: CreateMarker',
        ),
        const DeckButtonItem(
          id: 'folder_scenes',
          title: 'More Scenes',
          subtitle: '4 items',
          icon: LucideIcons.folderKanban,
          accentColor: DeckTheme.obsCyan,
          type: DeckItemType.folder,
          category: DeckActionCategory.obs,
          folderItems: [
            DeckButtonItem(
              id: 'sc_outro',
              title: 'Ending',
              subtitle: 'Credits',
              icon: LucideIcons.sparkles,
              accentColor: DeckTheme.creatorPurple,
              actionTarget: 'Scene: Ending',
            ),
            DeckButtonItem(
              id: 'sc_screen',
              title: 'Desktop',
              subtitle: 'Display 1',
              icon: LucideIcons.monitor,
              accentColor: DeckTheme.obsCyan,
              actionTarget: 'Scene: Desktop',
            ),
            DeckButtonItem(
              id: 'sc_cam2',
              title: 'Overhead',
              subtitle: 'Desk Cam',
              icon: LucideIcons.camera,
              accentColor: DeckTheme.activeGreen,
              actionTarget: 'Scene: Overhead Cam',
            ),
            DeckButtonItem(
              id: 'sc_privacy',
              title: 'Blur Screen',
              subtitle: 'Privacy',
              icon: LucideIcons.eyeOff,
              accentColor: DeckTheme.liveRed,
              actionTarget: 'Filter: Blur Toggle',
            ),
          ],
        ),
        const DeckButtonItem(
          id: 'death_counter',
          title: 'Win Streak',
          subtitle: 'Tap +/-',
          icon: LucideIcons.trophy,
          accentColor: DeckTheme.warnAmber,
          type: DeckItemType.counter,
          category: DeckActionCategory.streaming,
          counterValue: 7,
          colSpan: 2,
          rowSpan: 1,
        ),
        const DeckButtonItem(
          id: 'ad_break',
          title: 'Run Ad',
          subtitle: '90s Break',
          icon: LucideIcons.circleDollarSign,
          accentColor: DeckTheme.warnAmber,
          category: DeckActionCategory.streaming,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Twitch: Commercial 90s',
        ),
        const DeckButtonItem(
          id: 'emote_only',
          title: 'Emote Chat',
          subtitle: 'Slow Mode',
          icon: LucideIcons.smile,
          accentColor: DeckTheme.pinkAccent,
          category: DeckActionCategory.streaming,
          actionTarget: 'Twitch: EmoteOnly',
        ),
      ],
    ),
    DeckPage(
      id: 'mixer',
      name: 'Audio Mixer',
      icon: LucideIcons.slidersHorizontal,
      accentColor: DeckTheme.audioBlue,
      items: [
        const DeckButtonItem(
          id: 'knob_master',
          title: 'Master Vol',
          subtitle: 'Main Out',
          icon: LucideIcons.volume2,
          accentColor: DeckTheme.obsCyan,
          type: DeckItemType.knob,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Master',
          value: 0.78,
          isActive: true,
          colSpan: 2,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'knob_mic',
          title: 'Mic Gain',
          subtitle: 'Shure SM7B',
          icon: LucideIcons.mic,
          accentColor: DeckTheme.activeGreen,
          type: DeckItemType.knob,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Mic/Aux',
          value: 0.84,
          isActive: true,
          colSpan: 2,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'fader_game',
          title: 'Game',
          subtitle: 'Desktop',
          icon: LucideIcons.gamepad2,
          accentColor: DeckTheme.obsCyan,
          type: DeckItemType.slider,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Game',
          value: 0.72,
          isActive: true,
          colSpan: 1,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'fader_discord',
          title: 'Discord',
          subtitle: 'Voice Chat',
          icon: LucideIcons.headphones,
          accentColor: DeckTheme.creatorPurple,
          type: DeckItemType.slider,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Discord',
          value: 0.65,
          isActive: true,
          colSpan: 1,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'fader_music',
          title: 'Spotify',
          subtitle: 'Stream Safe',
          icon: LucideIcons.music,
          accentColor: DeckTheme.pinkAccent,
          type: DeckItemType.slider,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Spotify',
          value: 0.42,
          isActive: true,
          colSpan: 1,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'knob_monitor',
          title: 'Headphones',
          subtitle: 'Monitor',
          icon: LucideIcons.headphones,
          accentColor: DeckTheme.warnAmber,
          type: DeckItemType.knob,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Monitor',
          value: 0.60,
          isActive: true,
          colSpan: 1,
          rowSpan: 1,
        ),
        const DeckButtonItem(
          id: 'deafen',
          title: 'Deafen All',
          subtitle: 'Emergency',
          icon: LucideIcons.volumeX,
          accentColor: DeckTheme.liveRed,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: MuteAll',
        ),
        const DeckButtonItem(
          id: 'media_prev',
          title: 'Previous',
          subtitle: 'Track',
          icon: LucideIcons.skipBack,
          accentColor: DeckTheme.textSecondary,
          category: DeckActionCategory.audio,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Media: PreviousTrack',
        ),
        const DeckButtonItem(
          id: 'media_play',
          title: 'Play/Pause',
          subtitle: 'Lo-Fi Beats',
          icon: LucideIcons.play,
          accentColor: DeckTheme.activeGreen,
          category: DeckActionCategory.audio,
          actionTarget: 'Media: PlayPause',
          isActive: true,
        ),
        const DeckButtonItem(
          id: 'media_next',
          title: 'Next',
          subtitle: 'Track',
          icon: LucideIcons.skipForward,
          accentColor: DeckTheme.textSecondary,
          category: DeckActionCategory.audio,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Media: NextTrack',
        ),
        const DeckButtonItem(
          id: 'audio_ducking',
          title: 'Ducking',
          subtitle: 'Auto -6dB',
          icon: LucideIcons.audioLines,
          accentColor: DeckTheme.audioBlue,
          category: DeckActionCategory.audio,
          actionTarget: 'Audio: Sidechain',
          isActive: true,
        ),
      ],
    ),
    DeckPage(
      id: 'soundboard',
      name: 'Soundboard',
      icon: LucideIcons.audioLines,
      accentColor: DeckTheme.creatorPurple,
      items: [
        const DeckButtonItem(
          id: 'sfx_horn',
          title: 'Hype Horn',
          subtitle: '0:02',
          icon: LucideIcons.megaphone,
          accentColor: DeckTheme.warnAmber,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: hype_horn.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_rimshot',
          title: 'Rimshot',
          subtitle: '0:01',
          icon: LucideIcons.drum,
          accentColor: DeckTheme.obsCyan,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: rimshot.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_applause',
          title: 'Applause',
          subtitle: '0:04',
          icon: LucideIcons.partyPopper,
          accentColor: DeckTheme.activeGreen,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: applause.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_bruh',
          title: 'Vine Boom',
          subtitle: '0:01',
          icon: LucideIcons.zap,
          accentColor: DeckTheme.liveRed,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: boom.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_gg',
          title: 'GG Fanfare',
          subtitle: '0:03',
          icon: LucideIcons.award,
          accentColor: DeckTheme.creatorPurple,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: gg.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_cricket',
          title: 'Crickets',
          subtitle: '0:03',
          icon: LucideIcons.moon,
          accentColor: DeckTheme.audioBlue,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: crickets.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_alert',
          title: 'Alert Ping',
          subtitle: '0:01',
          icon: LucideIcons.bellRing,
          accentColor: DeckTheme.pinkAccent,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: alert.wav',
        ),
        const DeckButtonItem(
          id: 'sfx_stop_all',
          title: 'STOP ALL',
          subtitle: 'Kill Audio',
          icon: LucideIcons.square,
          accentColor: DeckTheme.liveRed,
          category: DeckActionCategory.soundboard,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'SFX: StopAll',
          isActive: true,
        ),
      ],
    ),
    DeckPage(
      id: 'macros',
      name: 'Macros & Lights',
      icon: LucideIcons.sparkles,
      accentColor: DeckTheme.macroOrange,
      items: [
        const DeckButtonItem(
          id: 'knob_keylight',
          title: 'Key Light',
          subtitle: '5600K Dimmer',
          icon: LucideIcons.sun,
          accentColor: DeckTheme.warnAmber,
          type: DeckItemType.knob,
          category: DeckActionCategory.lighting,
          actionTarget: 'Light: KeyLight_Left',
          value: 0.80,
          isActive: true,
          colSpan: 2,
          rowSpan: 2,
        ),
        const DeckButtonItem(
          id: 'rgb_bg',
          title: 'Studio RGB',
          subtitle: 'Cyberpunk',
          icon: LucideIcons.palette,
          accentColor: DeckTheme.creatorPurple,
          category: DeckActionCategory.lighting,
          actionTarget: 'WLED: Preset Cyberpunk',
          isActive: true,
        ),
        const DeckButtonItem(
          id: 'macro_tweet',
          title: 'Post Live',
          subtitle: 'Multi-Action',
          icon: LucideIcons.rocket,
          accentColor: DeckTheme.obsCyan,
          category: DeckActionCategory.macro,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Macro: AnnounceLive',
        ),
        const DeckButtonItem(
          id: 'macro_clip_share',
          title: 'Clip + Chat',
          subtitle: 'Auto-Post',
          icon: LucideIcons.share2,
          accentColor: DeckTheme.activeGreen,
          category: DeckActionCategory.macro,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Macro: ShareLastClip',
        ),
        const DeckButtonItem(
          id: 'app_obs',
          title: 'Focus OBS',
          subtitle: 'Window',
          icon: LucideIcons.layers,
          accentColor: DeckTheme.audioBlue,
          category: DeckActionCategory.system,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'App: obs64.exe',
        ),
        const DeckButtonItem(
          id: 'app_discord',
          title: 'Discord',
          subtitle: 'Launch',
          icon: LucideIcons.messageSquare,
          accentColor: DeckTheme.creatorPurple,
          category: DeckActionCategory.system,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'App: Discord.exe',
        ),
        const DeckButtonItem(
          id: 'macro_screenshot',
          title: 'Screenshot',
          subtitle: 'Win+Shift+S',
          icon: LucideIcons.camera,
          accentColor: DeckTheme.macroOrange,
          category: DeckActionCategory.macro,
          behavior: DeckActionBehavior.momentary,
          actionTarget: 'Hotkey: Win+Shift+S',
        ),
        const DeckButtonItem(
          id: 'macro_panic',
          title: 'Panic Mute',
          subtitle: 'Cam + Mic',
          icon: LucideIcons.shieldAlert,
          accentColor: DeckTheme.liveRed,
          category: DeckActionCategory.macro,
          actionTarget: 'Macro: PanicMute',
        ),
      ],
    ),
  ];
}
