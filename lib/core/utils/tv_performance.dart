import 'package:purevideo/core/utils/device_utils.dart';

/// Centralne limity dla starszych/słabszych Android TV.
///
/// Profil docelowy (symulacja): Android TV 9 / API 28, telewizor 4K,
/// około 2 GB RAM i słabszy SoC — typowy scenariusz Sony Bravia z Androidem 9.
/// Rozmiar 55" jest fizyczny i sam w sobie nie zmienia kosztu renderowania;
/// istotne są rozdzielczość i sprzęt. Tryb Lite wykrywa urządzenie po API,
/// deklaracji low-RAM i pamięci, a nie po marce/rozmiarze telewizora.
///
/// Telefony oraz nowsze / mocniejsze TV zachowują dotychczasowy UI.
class TvPerformance {
  TvPerformance._();

  /// Tryb oszczędny: TV z Androidem <= 9, <= 3 GB RAM lub low-RAM flag.
  static bool get lite => DeviceUtils.isLowEndTv;

  // --- Obrazy i pamięć ----------------------------------------------------

  /// Karta ma ok. 132 dp; 176 px wystarcza na Bravię i obniża decode/RAM.
  static int get posterDecodeWidth => lite ? 176 : 280;

  /// Banner może korzystać z większego źródła niż plakat w karcie.
  static int get heroDecodeWidth => lite ? 480 : 600;

  /// Mniejsza liczba równoległych downloadów ogranicza dekodowanie JPEG
  /// i skoki CPU na słabym, wielordzeniowym ARM.
  static int get maxConcurrentPosters => lite ? 2 : 6;
  static int get maxMemoryPosters => lite ? 80 : 260;
  static int get maxMemoryPosterBytes =>
      lite ? 28 * 1024 * 1024 : 72 * 1024 * 1024;

  /// Flutter ImageCache (dekodowane obrazy) — poza cache skompresowanych bajtów.
  static int get imageCacheEntries => lite ? 80 : 160;
  static int get imageCacheBytes => lite ? 24 * 1024 * 1024 : 56 * 1024 * 1024;

  // --- Budowanie list -----------------------------------------------------

  /// Zmniejsza liczbę kart tworzonych poza ekranem w każdej osi przewijania.
  static double get verticalCacheExtent => lite ? 120 : 400;
  static double get horizontalCacheExtent => lite ? 120 : 500;

  // --- GPU / focus --------------------------------------------------------

  /// Na Lite billboard dostaje jeden prosty overlay zamiast kilku gradientów.
  static bool get enableShadows => !lite;
  static bool get enableExpensiveGradients => !lite;
  static bool get badgeOnEveryCard => !lite;

  /// Animacja szerokości 132 -> 340 dp przesuwa i ponownie układa sąsiednie
  /// elementy na każdej klatce. Na Lite geometria pozostaje stała.
  static bool get animateCardWidth => !lite;
  static bool get animateFocusScale => !lite;

  // --- Sieć / Filmweb -----------------------------------------------------

  /// Podgląd pobieramy dopiero po dłuższej pauzie w nawigacji pilotem.
  static Duration get previewDebounce => lite
      ? const Duration(milliseconds: 900)
      : const Duration(milliseconds: 450);

  // --- Odtwarzacz ---------------------------------------------------------

  /// Zmniejsza rezerwę pamięci mpv; może nieco skrócić zapas przy słabej sieci.
  static int get playerBufferBytes =>
      lite ? 16 * 1024 * 1024 : 32 * 1024 * 1024;
  static int get playerCacheSecs => lite ? 30 : 60;
  static int get playerReadaheadSecs => lite ? 15 : 30;
  static int get playerDemuxerMaxBytes =>
      lite ? 16 * 1024 * 1024 : 32 * 1024 * 1024;
  static int get playerDemuxerBackBytes =>
      lite ? 8 * 1024 * 1024 : 16 * 1024 * 1024;
}
