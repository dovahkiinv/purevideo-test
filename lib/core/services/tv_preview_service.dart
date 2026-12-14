import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:purevideo/core/services/merg_service.dart';
import 'package:purevideo/core/utils/tv_performance.dart';
import 'package:purevideo/data/models/movie_model.dart';
import 'package:purevideo/data/repositories/filmweb/filmweb_info_repository.dart';

class TvMoviePreview {
  final int? year;
  final String plot;
  final String originalTitle;

  const TvMoviePreview({
    this.year,
    required this.plot,
    this.originalTitle = '',
  });
}

class _PreviewListenable extends ChangeNotifier
    implements ValueListenable<TvMoviePreview?> {
  _PreviewListenable(this._value);

  TvMoviePreview? _value;
  int _activeListenerCount = 0;

  @override
  TvMoviePreview? get value => _value;

  set value(TvMoviePreview? next) {
    if (identical(_value, next)) return;
    _value = next;
    notifyListeners();
  }

  bool get hasActiveListeners => _activeListenerCount > 0;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _activeListenerCount++;
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (_activeListenerCount > 0) _activeListenerCount--;
  }
}

/// Debounced Filmweb metadata cache. Each title has its own ValueListenable,
/// so fetching a preview updates only the currently interested hero/card footer
/// instead of rebuilding every TV row on the screen.
class TvPreviewService {
  final FilmwebInfoRepository _filmwebRepo;

  TvPreviewService(this._filmwebRepo);

  final LinkedHashMap<String, TvMoviePreview> _cache =
      LinkedHashMap<String, TvMoviePreview>();
  final LinkedHashMap<String, _PreviewListenable> _notifiers =
      LinkedHashMap<String, _PreviewListenable>();
  final Set<String> _inFlight = {};
  final Set<String> _failed = {};
  Timer? _debounce;

  String _keyFor(MovieModel movie) {
    final norm = MergeService.normalizeTitle(movie.title);
    final isSeries = movie.services.any((s) {
      final cat = (s.category ?? '').toLowerCase();
      final url = s.url.toLowerCase();
      return cat.contains('serial') ||
          url.contains('/s/') ||
          url.contains('/serie/') ||
          url.contains('serial');
    });
    return '$norm|${isSeries ? "s" : "m"}';
  }

  TvMoviePreview? getCached(MovieModel movie) => _cache[_keyFor(movie)];

  /// A stable, per-title listenable. Reusing it prevents every preview response
  /// from notifying all home rows at once.
  ValueListenable<TvMoviePreview?> listenableFor(MovieModel movie) {
    final key = _keyFor(movie);
    final existing = _notifiers.remove(key);
    if (existing != null) {
      _notifiers[key] = existing;
      return existing;
    }

    final notifier = _PreviewListenable(_cache[key]);
    _notifiers[key] = notifier;
    _trimNotifiers(protectedKey: key);
    return notifier;
  }

  void _trimNotifiers({required String protectedKey}) {
    const maxNotifiers = 32;
    if (_notifiers.length <= maxNotifiers) return;
    final keys = _notifiers.keys.toList(growable: false);
    for (final key in keys) {
      if (_notifiers.length <= maxNotifiers) break;
      if (key == protectedKey) continue;
      final notifier = _notifiers[key];
      if (notifier != null && !notifier.hasActiveListeners) {
        _notifiers.remove(key);
        notifier.dispose();
      }
    }
  }

  void requestPreview(MovieModel movie) {
    final key = _keyFor(movie);
    if (key.startsWith('|') ||
        _cache.containsKey(key) ||
        _inFlight.contains(key) ||
        _failed.contains(key)) {
      return;
    }

    _debounce?.cancel();
    _debounce = Timer(TvPerformance.previewDebounce, () {
      _fetchPreview(movie, key);
    });
  }

  Future<void> _fetchPreview(MovieModel movie, String key) async {
    if (_cache.containsKey(key) || _inFlight.contains(key)) return;
    _inFlight.add(key);

    final isSeries = key.endsWith('|s');
    final cleanQuery = movie.title
        .replaceAll(RegExp(r'\(\d{4}\)'), '')
        .replaceAll(
          RegExp(
            r'\b(PL|LEKTOR|NAPISY|DUBBING|HD|CAM|4K)\b',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (cleanQuery.isEmpty) {
      _inFlight.remove(key);
      return;
    }

    try {
      final match = await _filmwebRepo
          .searchTopPreview(cleanQuery, isSeries: isSeries)
          .timeout(const Duration(seconds: 4));

      if (match != null) {
        final preview = TvMoviePreview(
          year: match.year > 1900 ? match.year : null,
          plot: match.plot.trim(),
          originalTitle: match.originalTitle.trim(),
        );
        _cache.remove(key);
        _cache[key] = preview;
        if (_cache.length > 120) {
          _cache.remove(_cache.keys.first);
        }
        final notifier = _notifiers[key];
        if (notifier != null) notifier.value = preview;
      } else {
        _failed.add(key);
      }
    } catch (_) {
      _failed.add(key);
    } finally {
      _inFlight.remove(key);
    }
  }

  void dispose() {
    _debounce?.cancel();
    for (final notifier in _notifiers.values) {
      notifier.dispose();
    }
    _notifiers.clear();
  }
}
