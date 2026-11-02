import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tj_connect/l10n/strings.dart';

/// One wallpaper preset: a two-stop vertical gradient behind the message
/// list. Presets are tuned so both light and dark message bubbles stay
/// readable (bubbles are opaque; the gradient only fills the gaps).
class ChatWallpaperPreset {
  final String id;
  final Color top;
  final Color bottom;

  const ChatWallpaperPreset({
    required this.id,
    required this.top,
    required this.bottom,
  });

  /// Label resolved in the current app language.
  String get label {
    switch (id) {
      case 'sand':
        return S.wallpaperSand;
      case 'ocean':
        return S.wallpaperOcean;
      case 'forest':
        return S.wallpaperForest;
      case 'sunset':
        return S.wallpaperSunset;
      case 'lavender':
        return S.wallpaperLavender;
      case 'rose':
        return S.wallpaperRose;
      case 'slate':
        return S.wallpaperSlate;
      case 'mint':
        return S.wallpaperMint;
      default:
        return S.wallpaperDefault;
    }
  }
}

/// Per-chat wallpapers stored locally in SharedPreferences.
///
/// Deliberately local-only: no Firestore writes, no message-schema
/// changes, no network calls. Reads are cached in memory so the chat
/// screen does not await prefs on every rebuild.
class ChatWallpaperService {
  static const String defaultId = 'default';

  static const List<ChatWallpaperPreset> presets =
      <ChatWallpaperPreset>[
    ChatWallpaperPreset(
        id: 'sand',
        top: Color(0xFFF6ECD6),
        bottom: Color(0xFFE3D1A8)),
    ChatWallpaperPreset(
        id: 'ocean',
        top: Color(0xFFD6E9F5),
        bottom: Color(0xFFA8CDE9)),
    ChatWallpaperPreset(
        id: 'forest',
        top: Color(0xFFDEE9DB),
        bottom: Color(0xFFB9D4C0)),
    ChatWallpaperPreset(
        id: 'sunset',
        top: Color(0xFFFBDCC6),
        bottom: Color(0xFFF4B892)),
    ChatWallpaperPreset(
        id: 'lavender',
        top: Color(0xFFE6DFF9),
        bottom: Color(0xFFC8BBEA)),
    ChatWallpaperPreset(
        id: 'rose',
        top: Color(0xFFF8DFE6),
        bottom: Color(0xFFEFBED0)),
    ChatWallpaperPreset(
        id: 'slate',
        top: Color(0xFF33404F),
        bottom: Color(0xFF161E29)),
    ChatWallpaperPreset(
        id: 'mint',
        top: Color(0xFFDFF4EB),
        bottom: Color(0xFFB7E4D3)),
  ];

  static final Map<String, String> _cache = <String, String>{};

  static String _prefKey(String chatId) =>
      'chat_wallpaper_$chatId';

  /// Wallpaper id for [chatId]; [defaultId] when unset or on any error.
  static Future<String> get(String chatId) async {
    final String? hit = _cache[chatId];
    if (hit != null) return hit;
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      final String v =
          prefs.getString(_prefKey(chatId)) ?? defaultId;
      final String id =
          (v == defaultId || presetFor(v) != null)
              ? v
              : defaultId;
      _cache[chatId] = id;
      return id;
    } catch (_) {
      return defaultId;
    }
  }

  static Future<void> set(String chatId, String id) async {
    final String safeId =
        (id == defaultId || presetFor(id) != null)
            ? id
            : defaultId;
    _cache[chatId] = safeId;
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      await prefs.setString(_prefKey(chatId), safeId);
    } catch (_) {
      // Local-only setting: a failed write just keeps the cached value.
    }
  }

  static ChatWallpaperPreset? presetFor(String id) {
    for (final ChatWallpaperPreset p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Gradient colors for [id]; null for [defaultId]/unknown, meaning the
  /// caller should fall back to the theme's chat background.
  static List<Color>? gradientColors(String id) {
    final ChatWallpaperPreset? p = presetFor(id);
    if (p == null) return null;
    return <Color>[p.top, p.bottom];
  }
}
