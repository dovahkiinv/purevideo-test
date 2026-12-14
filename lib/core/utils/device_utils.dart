import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DeviceUtils {
  static const MethodChannel _channel = MethodChannel('purevideo/device');
  static bool _isTv = false;

  // Dane urządzenia (Sony Bravia Android 9: sdkInt=28, RAM ~2 GB, 4K).
  // Wypełniane przez MainActivity.getDeviceInfo, z bezpiecznymi fallbackami.
  static int _sdkInt = 0;
  static int _totalRamMb = 0;
  static int _screenWidthPx = 0;
  static int _screenHeightPx = 0;
  static bool _isLowRamDevice = false;

  static bool get isTv => _isTv;
  static int get sdkInt => _sdkInt;
  static int get totalRamMb => _totalRamMb;
  static int get screenWidthPx => _screenWidthPx;
  static int get screenHeightPx => _screenHeightPx;
  static bool get isLowRamDevice => _isLowRamDevice;

  /// Słaby TV = TV z Androidem <= 9 albo <= 3 GB RAM,
  /// albo oznaczony przez system jako low-RAM. Profil jest heurystyką,
  /// nie identyfikuje konkretnego modelu/rozmiaru telewizora.
  static bool get isLowEndTv {
    if (!_isTv) return false;
    if (_isLowRamDevice) return true;
    if (_sdkInt > 0 && _sdkInt <= 28) return true; // Android 9 i starsze
    if (_totalRamMb > 0 && _totalRamMb <= 3072) return true; // <= 3 GB
    // Brak odpowiedzi kanału natywnego: zachowawczo wybieramy Lite dla TV.
    return _sdkInt == 0 && _totalRamMb == 0;
  }

  static Future<void> init() async {
    try {
      final res = await _channel.invokeMethod<bool>('isTv');
      _isTv = res ?? false;
    } catch (_) {
      _isTv = false;
    }
    try {
      final info = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getDeviceInfo',
      );
      if (info != null) {
        _sdkInt = (info['sdkInt'] as num?)?.toInt() ?? 0;
        _totalRamMb = (info['totalRamMb'] as num?)?.toInt() ?? 0;
        _screenWidthPx = (info['screenWidthPx'] as num?)?.toInt() ?? 0;
        _screenHeightPx = (info['screenHeightPx'] as num?)?.toInt() ?? 0;
        _isLowRamDevice = (info['isLowRamDevice'] as bool?) ?? false;
      }
    } catch (_) {
      // Stary APK / brak kanału — zostają fallbacki (isLowEndTv = true na TV).
    }
  }

  static bool isWideLayout(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return _isTv || size.width >= 680;
  }
}
