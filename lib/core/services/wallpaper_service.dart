import 'package:flutter/services.dart';

// TODO (Fase 4): Implementasikan renderer Canvas (dart:ui) untuk menggambar
// blok Kanji floating tanpa kotak/border (monokrom hitam-putih) tepat di bawah
// jam horizontal lock screen (Y = 28% hingga 39%) dengan tipografi Kanji light
// (FontWeight.w300), lalu simpan ke PNG dan kirim ke native Kotlin via MethodChannel.

class WallpaperService {
  static const MethodChannel _channel = MethodChannel('com.nihongopace/wallpaper');

  /// Safe zone vertikal tepat di bawah jam horizontal lock screen (Y = 28% - 39%).
  static const double safeZoneTopRatio = 0.28;
  static const double safeZoneBottomRatio = 0.39;

  /// Gaya visual lock screen:
  /// - Monokrom hitam-putih (Hitam pekat teks putih / Putih bersih teks hitam)
  /// - Borderless / floating typography (tanpa kotak kartu atau box belakang Kanji)
  /// - Kanji menggunakan bobot Light (FontWeight.w300), tidak bold
  static const bool monochromeOnly = true;
  static const bool borderlessLayout = true;
  static const int kanjiFontWeightValue = 300; // FontWeight.w300 (Light)

  static Future<bool> setLockScreenWallpaper(String imagePath) async {
    final result = await _channel.invokeMethod<bool>(
      'setLockScreenWallpaper',
      {'imagePath': imagePath},
    );
    return result ?? false;
  }

  /// Konversi sederhana Hiragana/Katakana ke Romaji untuk baris bacaan wallpaper
  /// (contoh: "やま" -> "yama" sehingga tampil "yama ・ やま").
  static String kanaToRomaji(String input) {
    final normalized = _katakanaToHiragana(input.trim());
    final buffer = StringBuffer();
    int i = 0;
    while (i < normalized.length) {
      final ch = normalized[i];
      if (ch == 'っ' && i + 1 < normalized.length) {
        final next = _matchRomaji(normalized, i + 1);
        if (next != null && next.romaji.isNotEmpty) {
          buffer.write(next.romaji[0]);
          i++;
          continue;
        }
      }
      final match = _matchRomaji(normalized, i);
      if (match != null) {
        buffer.write(match.romaji);
        i += match.length;
      } else {
        buffer.write(ch);
        i++;
      }
    }
    return buffer.toString();
  }

  static String _katakanaToHiragana(String input) {
    final codes = input.runes.map((r) {
      if (r >= 0x30A1 && r <= 0x30F6) return r - 0x60;
      return r;
    });
    return String.fromCharCodes(codes);
  }

  static ({String romaji, int length})? _matchRomaji(String text, int index) {
    if (index + 2 <= text.length) {
      final pair = text.substring(index, index + 2);
      final mapped = _digraphs[pair];
      if (mapped != null) return (romaji: mapped, length: 2);
    }
    final single = text[index];
    final mapped = _monographs[single];
    if (mapped != null) return (romaji: mapped, length: 1);
    return null;
  }

  static const Map<String, String> _digraphs = {
    'きゃ': 'kya', 'きゅ': 'kyu', 'きょ': 'kyo',
    'しゃ': 'sha', 'しゅ': 'shu', 'しょ': 'sho',
    'ちゃ': 'cha', 'ちゅ': 'chu', 'ちょ': 'cho',
    'にゃ': 'nya', 'にゅ': 'nyu', 'にょ': 'nyo',
    'ひゃ': 'hya', 'ひゅ': 'hyu', 'ひょ': 'hyo',
    'みゃ': 'mya', 'みゅ': 'myu', 'みょ': 'myo',
    'りゃ': 'rya', 'りゅ': 'ryu', 'りょ': 'ryo',
    'ぎゃ': 'gya', 'ぎゅ': 'gyu', 'ぎょ': 'gyo',
    'じゃ': 'ja', 'じゅ': 'ju', 'じょ': 'jo',
    'びゃ': 'bya', 'びゅ': 'byu', 'びょ': 'byo',
    'ぴゃ': 'pya', 'ぴゅ': 'pyu', 'ぴょ': 'pyo',
  };

  static const Map<String, String> _monographs = {
    'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
    'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
    'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
    'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
    'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
    'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
    'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
    'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
    'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
    'わ': 'wa', 'を': 'o', 'ん': 'n',
    'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
    'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
    'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
    'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
    'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
    'ー': '-',
  };
}
