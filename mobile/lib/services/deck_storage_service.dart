import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/deck_models.dart';

/// Persists custom pages, keycaps, icons, and layout order locally on device.
class DeckStorageService {
  static const _pagesKey = 'stream_desk_pages_v1';

  static const List<IconData> _knownIcons = [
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
    Icons.keyboard_rounded,
    LucideIcons.home,
    LucideIcons.layoutGrid,
    LucideIcons.zap,
  ];

  static IconData _resolveConstIcon(int? codePoint) {
    if (codePoint == null) return Icons.bolt_rounded;
    for (final icon in _knownIcons) {
      if (icon.codePoint == codePoint) return icon;
    }
    return Icons.bolt_rounded;
  }

  Future<List<DeckPage>?> loadPages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pagesKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((p) => _decodePage(p as Map<String, dynamic>)).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> savePages(List<DeckPage> pages) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(pages.map(_encodePage).toList());
      await prefs.setString(_pagesKey, encoded);
    } catch (_) {
      // Ignore storage errors in headless tests
    }
  }

  Map<String, dynamic> _encodePage(DeckPage page) {
    return {
      'id': page.id,
      'name': page.name,
      'accentColor': page.accentColor.toARGB32(),
      'items': page.items.map(_encodeItem).toList(),
    };
  }

  DeckPage _decodePage(Map<String, dynamic> m) {
    final rawItems = (m['items'] as List<dynamic>? ?? const []);
    return DeckPage(
      id: m['id']?.toString() ?? 'home',
      name: m['name']?.toString() ?? 'Home',
      icon: LucideIcons.layoutGrid,
      accentColor: Color((m['accentColor'] as num?)?.toInt() ?? 0xFF00D2FF),
      items: rawItems
          .map((e) => _decodeItem(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> _encodeItem(DeckButtonItem item) {
    return {
      'id': item.id,
      'title': item.title,
      'iconCodePoint': item.icon.codePoint,
      'iconName': item.iconName,
      'iconBytes': item.iconBytes != null ? base64Encode(item.iconBytes!) : null,
      'accentColor': item.accentColor.toARGB32(),
      'type': item.type.name,
      'actionTarget': item.actionTarget,
      'value': item.value,
      'isActive': item.isActive,
    };
  }

  DeckButtonItem _decodeItem(Map<String, dynamic> m) {
    final typeName = m['type']?.toString() ?? 'button';
    final type = DeckItemType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => DeckItemType.button,
    );
    final codePoint = (m['iconCodePoint'] as num?)?.toInt();
    final icon = _resolveConstIcon(codePoint);

    final rawBytes = m['iconBytes']?.toString();
    final bytes = rawBytes != null && rawBytes.isNotEmpty
        ? base64Decode(rawBytes)
        : null;

    return DeckButtonItem(
      id: m['id']?.toString() ?? 'key',
      title: m['title']?.toString() ?? 'Action',
      icon: icon,
      iconName: m['iconName']?.toString(),
      iconBytes: bytes,
      accentColor: Color((m['accentColor'] as num?)?.toInt() ?? 0xFF3B82F6),
      type: type,
      actionTarget: m['actionTarget']?.toString(),
      value: (m['value'] as num?)?.toDouble() ?? 0.75,
      isActive: m['isActive'] as bool? ?? true,
    );
  }
}
