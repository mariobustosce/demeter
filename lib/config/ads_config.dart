import 'package:flutter/foundation.dart';

/// IDs de AdMob centralizados.
///
/// En debug se usan siempre los IDs de prueba de Google. En release se usan
/// los IDs reales; un formato que todavía no tiene ID real devuelve `null` y
/// no se carga, para no mostrar anuncios de prueba en producción.
///
/// Los App ID no pueden vivir aquí porque los lee el sistema antes que Dart:
/// están en `android/app/src/main/AndroidManifest.xml`
/// (`com.google.android.gms.ads.APPLICATION_ID`) y en `ios/Runner/Info.plist`
/// (`GADApplicationIdentifier`). El de Android ya es el real; el de iOS sigue
/// siendo de prueba.
class AdsConfig {
  AdsConfig._();

  // --- IDs de prueba oficiales de Google (no generan ingresos) ---
  static const String _testAndroidBanner =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _testIosBanner = 'ca-app-pub-3940256099942544/2934735716';
  static const String _testAndroidInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _testIosInterstitial =
      'ca-app-pub-3940256099942544/4411468910';

  // --- Ad Unit ID reales (cuenta de AdMob de Windows Demeter) ---
  // TODO(admob): faltan los dos de iOS (junto
  // con el App ID real del Info.plist).
  static const String _prodAndroidBanner =
      'ca-app-pub-1288549937066196/7295733058';
  static const String _prodIosBanner = '';
  static const String _prodAndroidInterstitial =
      'ca-app-pub-1288549937066196/3176524649';
  static const String _prodIosInterstitial = '';

  static bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  /// Ad Unit ID del banner del home para la plataforma actual, o `null` si
  /// en release todavía no hay uno real.
  static String? get bannerAdUnitId => _pick(
        test: _isIos ? _testIosBanner : _testAndroidBanner,
        prod: _isIos ? _prodIosBanner : _prodAndroidBanner,
      );

  /// Ad Unit ID del intersticial de las consultas al oráculo, o `null` si en
  /// release todavía no hay uno real.
  static String? get interstitialAdUnitId => _pick(
        test: _isIos ? _testIosInterstitial : _testAndroidInterstitial,
        prod: _isIos ? _prodIosInterstitial : _prodAndroidInterstitial,
      );

  static String? _pick({required String test, required String prod}) {
    if (kDebugMode) return test;
    return prod.isEmpty ? null : prod;
  }
}
