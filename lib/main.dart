import 'dart:io';
import 'dart:ui';

import 'package:fast_cached_network_image/fast_cached_network_image.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:purevideo/core/services/media_service.dart';
import 'package:purevideo/core/services/poster_cache_service.dart';
import 'package:purevideo/core/services/extra_sources_service.dart';
import 'package:purevideo/core/services/app_update_service.dart';
import 'package:purevideo/core/services/settings_service.dart';
import 'package:purevideo/core/services/watched_service.dart';
import 'package:purevideo/core/utils/device_utils.dart';
import 'package:purevideo/core/utils/tv_performance.dart';
import 'package:purevideo/di/adapters_container.dart';
import 'package:purevideo/di/injection_container.dart';
import 'package:purevideo/presentation/global/widgets/app.dart';
import 'package:serious_python/serious_python.dart';

import 'firebase_options.dart';

class _TvMemoryPressureObserver with WidgetsBindingObserver {
  @override
  void didHaveMemoryPressure() {
    if (!TvPerformance.lite) return;
    PosterCacheService.instance.trimMemoryCache();
    final imageCache = PaintingBinding.instance.imageCache;
    imageCache.clear();
    imageCache.clearLiveImages();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Wykrywamy TV przed cięższymi initami. Na API 28/małym RAM pomijamy
  // Analytics i odkładamy uruchomienie interpretera Pythona do po pierwszej
  // klatce, aby start UI nie konkurował z nawigacją pilotem.
  await DeviceUtils.init();
  final lite = TvPerformance.lite;
  if (DeviceUtils.isTv) {
    debugPrint(
      'TV profile: sdk=${DeviceUtils.sdkInt}, '
      'ram=${DeviceUtils.totalRamMb}MB, '
      'display=${DeviceUtils.screenWidthPx}x${DeviceUtils.screenHeightPx}, '
      'lite=$lite',
    );
  }
  if (lite) {
    WidgetsBinding.instance.addObserver(_TvMemoryPressureObserver());
  }

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Analytics na TV nie daje nic (brak kliknięć myszą, pilot), a kosztuje
    // sieć + pamięć w tle. Crashlytics zostaje (tanie, tylko przy błędzie).
    if (!lite) {
      FirebaseAnalytics.instance;
    }
    FlutterError.onError = (errorDetails) {
      try {
        FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
      } catch (_) {}
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      try {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      } catch (_) {}
      return true;
    };
  } catch (e) {
    debugPrint('Firebase init skipped: $e');
  }

  try {
    await FastCachedImageConfig.init(clearCacheAfter: const Duration(days: 7));
  } catch (e) {
    debugPrint('FastCachedImageConfig init error: $e');
  }

  try {
    MediaKit.ensureInitialized();
  } catch (e) {
    debugPrint('MediaKit init skipped: $e');
  }
  Hive.init((await getApplicationDocumentsDirectory()).path);

  setupHiveAdapters();
  setupInjection();
  await getIt<SettingsService>().init();
  if (getIt<SettingsService>().extraSourcesEnabled) {
    getIt<ExtraSourcesService>().syncRemoteSources();
  }
  getIt<AppUpdateService>().checkForUpdates();
  await getIt<WatchedService>().init();
  try {
    await getIt<MediaService>().init();
  } catch (e) {
    debugPrint('MediaService init skipped: $e');
  }

  // ImageCache: na 2 GB TV 56 MB + 160 wpisów = presja na GC i swap.
  // Lite: 24 MB / 80 wpisów (TvPerformance). Telefony bez zmian.
  if (DeviceUtils.isTv) {
    PaintingBinding.instance.imageCache.maximumSize =
        TvPerformance.imageCacheEntries;
    PaintingBinding.instance.imageCache.maximumSizeBytes =
        TvPerformance.imageCacheBytes;
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  try {
    if (DeviceUtils.isTv) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  } catch (e) {
    debugPrint('SystemChrome init skipped: $e');
  }

  try {
    final sd = await getApplicationSupportDirectory();
    final fd = Directory('${sd.path}/flet/app');
    if (await fd.exists() &&
        !await File('${fd.path}/.purevideo_v43').exists()) {
      debugPrint('Upgrading app.zip to v41');
      await fd.delete(recursive: true);
    }
  } catch (_) {}

  runApp(PureVideoApp());

  // Python (serious_python) startuje interpreter + rozpakowuje app.zip —
  // na słabym TV to kilka sekund 100% CPU na A53. Nie startujemy go
  // przed runApp(), tylko po pierwszej klatce (i z opóźnieniem na Lite),
  // żeby pierwsze przesunięcie pilotem nie zacinało się od init Pythona.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (lite) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    SeriousPython.run('app/app.zip').then((log) {
      debugPrint('Python log: $log');
    }).catchError((error) {
      debugPrint('Error executing Python code: $error');
    });
  });
}
