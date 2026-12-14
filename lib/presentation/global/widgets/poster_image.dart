import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:purevideo/core/services/poster_cache_service.dart';
import 'package:purevideo/core/utils/tv_performance.dart';

class PosterImage extends StatefulWidget {
  final String url;
  final Map<String, String>? headers;
  final List<PosterCandidate> fallbacks;
  final String? title;
  final BoxFit fit;
  final Alignment alignment;
  final int decodeWidth;

  const PosterImage({
    super.key,
    required this.url,
    this.headers,
    this.fallbacks = const [],
    this.title,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.topCenter,
    // 0 = auto (TV Lite: 176, telefon: 280). Jawne wartości (hero 600)
    // nadal działają, ale na Lite są przycinane w build().
    this.decodeWidth = 0,
  });

  static String normalizeUrl(String raw, {bool smallCard = true}) {
    var u = raw.trim();
    if (u.isEmpty || u.startsWith('data:')) return '';
    if (u.startsWith('//')) {
      u = 'https:$u';
    }
    if (u.startsWith('http://')) {
      final lower = u.toLowerCase();
      if (lower.contains('tmdb.org') ||
          lower.contains('ekino.ws') ||
          lower.contains('obejrzyj.to') ||
          lower.contains('filman.cc') ||
          lower.contains('docchi.pl') ||
          lower.contains('bajeczki.org') ||
          lower.contains('myanimelist.net') ||
          lower.contains('anilist.co') ||
          lower.contains('fwcdn.pl')) {
        u = u.replaceFirst('http://', 'https://');
      }
    }
    if (u.contains('image.tmdb.org/t/p/')) {
      if (smallCard) {
        u = u
            .replaceFirst('/t/p/original/', '/t/p/w342/')
            .replaceFirst('/t/p/w1280/', '/t/p/w342/')
            .replaceFirst('/t/p/w780/', '/t/p/w342/')
            .replaceFirst('/t/p/w500/', '/t/p/w342/');
      } else {
        u = u.replaceFirst('/t/p/original/', '/t/p/w500/');
      }
    }
    return u;
  }

  @override
  State<PosterImage> createState() => _PosterImageState();
}

class _PosterImageState extends State<PosterImage> {
  Uint8List? _bytes;
  bool _failed = false;
  int _loadEpoch = 0;
  ImageProvider? _provider;
  int _providerWidth = 0;

  /// Efektywna szerokość dekodowania. Na Lite wszystkie obrazy kartowe
  /// (w tym wywołania z jawnym decodeWidth: 300) ograniczamy do 176 px;
  /// duże bannery/detail hero do 480 px.
  int get _effectiveDecodeWidth {
    final requested = widget.decodeWidth > 0
        ? widget.decodeWidth
        : TvPerformance.posterDecodeWidth;
    if (!TvPerformance.lite) return requested;
    if (widget.decodeWidth > 420) return TvPerformance.heroDecodeWidth;
    return requested < TvPerformance.posterDecodeWidth
        ? requested
        : TvPerformance.posterDecodeWidth;
  }

  bool get _isSmallCard {
    final requested = widget.decodeWidth > 0
        ? widget.decodeWidth
        : TvPerformance.posterDecodeWidth;
    return requested <= 420;
  }

  List<PosterCandidate> _normalizedFallbacks() {
    return widget.fallbacks
        .map(
          (c) => PosterCandidate(
            url: PosterImage.normalizeUrl(c.url, smallCard: _isSmallCard),
            headers: c.headers,
          ),
        )
        .where((c) => c.url.isNotEmpty)
        .toList();
  }

  void _initLoad() {
    _loadEpoch++;
    _provider = null;
    _providerWidth = 0;
    final epoch = _loadEpoch;
    final cleanUrl = PosterImage.normalizeUrl(
      widget.url,
      smallCard: _isSmallCard,
    );
    final fallbacks = _normalizedFallbacks();

    if (cleanUrl.isEmpty && fallbacks.isEmpty) {
      _bytes = null;
      _failed = true;
      return;
    }

    final memHit = PosterCacheService.instance.getCachedSync(
      cleanUrl,
      fallbacks: fallbacks,
    );
    if (memHit != null) {
      _bytes = memHit;
      _failed = false;
      return;
    }

    _bytes = null;
    _failed = false;

    PosterCacheService.instance
        .loadPoster(cleanUrl, headers: widget.headers, fallbacks: fallbacks)
        .then((data) {
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        if (data != null) {
          _bytes = data;
          _failed = false;
        } else {
          _failed = true;
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  @override
  void didUpdateWidget(covariant PosterImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.decodeWidth != widget.decodeWidth ||
        oldWidget.fallbacks.length != widget.fallbacks.length) {
      _initLoad();
    }
  }

  @override
  void dispose() {
    _loadEpoch++; // unieważnia oczekujące .then() — brak setState po dispose
    super.dispose();
  }

  Widget _buildFallback() {
    final t = (widget.title ?? '').trim();
    return Container(
      color: const Color(0xFF1A1A1A),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.movie_creation_outlined,
            color: Color(0xFFE50914),
            size: 28,
          ),
          if (t.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              t,
              maxLines: 3,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return _buildFallback();
    }
    final bytes = _bytes;
    if (bytes == null) {
      return Container(color: const Color(0xFF1A1A1A));
    }
    // Provider tworzymy RAZ (cache w stanie), nie przy każdym buildzie —
    // focus/scroll nie powinien tworzyć nowych MemoryImage/ResizeImage.
    final decodeWidth = _effectiveDecodeWidth;
    if (_provider == null || _providerWidth != decodeWidth) {
      _providerWidth = decodeWidth;
      _provider = ResizeImage.resizeIfNeeded(
        decodeWidth,
        null,
        MemoryImage(bytes),
      );
    }
    final image = Image(
      image: _provider!,
      fit: widget.fit,
      alignment: widget.alignment,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => _buildFallback(),
    );
    // Na nowszych urządzeniach zachowujemy dotychczasową izolację repaintów;
    // na TV Lite odrzucamy dodatkową warstwę per plakat (karty mają już
    // granice repaintu na poziomie elementu/wiersza).
    return TvPerformance.lite ? image : RepaintBoundary(child: image);
  }
}
