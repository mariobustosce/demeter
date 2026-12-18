import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// El consentimiento para anuncios, con el SDK de Google (UMP) que trae
/// google_mobile_ads.
///
/// Google exige un aviso certificado para mostrar anuncios en la Unión
/// Europea, el Reino Unido y Suiza. El texto del aviso no vive aquí: se arma
/// en AdMob → Privacidad y mensajes. Fuera de esas regiones el SDK responde
/// que no hace falta preguntar y los anuncios salen como antes.
///
/// Orden que pide Google: pedir el estado, mostrar el aviso si corresponde y
/// solo entonces iniciar AdMob y pedir anuncios. Nada de eso bloquea el
/// arranque: el banner y el intersticial esperan a [puedePedirAnuncios].
class ConsentimientoAnuncios {
  ConsentimientoAnuncios();

  /// Instancia que usa la app. Los tests pueden reemplazarla.
  static ConsentimientoAnuncios instance = ConsentimientoAnuncios();

  /// Para probar el aviso de la UE en un teléfono de fuera de ella, sin tocar
  /// el código: `--dart-define=UMP_DISPOSITIVO_PRUEBA=<id>` (el id lo escribe
  /// el SDK en logcat la primera vez). En release no tiene efecto.
  static const _dispositivoPrueba = String.fromEnvironment(
    'UMP_DISPOSITIVO_PRUEBA',
  );

  /// `true` cuando ya se pueden pedir anuncios: hay consentimiento, o en la
  /// región del usuario no hace falta, y AdMob terminó de iniciarse.
  final ValueNotifier<bool> puedePedirAnuncios = ValueNotifier(false);

  /// `true` si el usuario tiene derecho a cambiar su elección (UE, Reino
  /// Unido, Suiza): entonces el menú de la cuenta muestra «Privacidad de
  /// anuncios».
  final ValueNotifier<bool> muestraOpciones = ValueNotifier(false);

  bool _reuniendo = false;
  bool _admobIniciado = false;

  /// Pide el estado del consentimiento, muestra el aviso si hace falta e
  /// inicia AdMob cuando se puede. Se llama una vez al arrancar.
  Future<void> reunir() async {
    if (_reuniendo) return;
    _reuniendo = true;
    try {
      try {
        await _actualizarEstado();
      } catch (e) {
        // Sin red: vale la elección guardada de una sesión anterior, si la
        // hay. Sin ella no se piden anuncios en esta sesión.
        debugPrint('Estado del consentimiento sin actualizar: $e');
        await _iniciarSiSePuede();
        return;
      }
      // La elección de una sesión anterior ya sirve: no hay que esperar al
      // formulario para empezar a cargar anuncios.
      await _iniciarSiSePuede();
      final error = await _mostrarAvisoSiHaceFalta();
      if (error != null) {
        debugPrint('Aviso de consentimiento: ${error.message}');
      }
      await _actualizarOpciones();
      await _iniciarSiSePuede();
    } catch (e) {
      // Sin el SDK (o un fallo del canal nativo): sin anuncios esta sesión.
      debugPrint('Consentimiento de anuncios falló: $e');
    } finally {
      _reuniendo = false;
    }
  }

  /// Vuelve a abrir el aviso para que el usuario cambie lo que eligió.
  Future<void> mostrarOpciones() async {
    final completer = Completer<FormError?>();
    unawaited(ConsentForm.showPrivacyOptionsForm(completer.complete));
    final error = await completer.future;
    if (error != null) debugPrint('Opciones de privacidad: ${error.message}');
    await _iniciarSiSePuede();
  }

  Future<void> _actualizarEstado() {
    final completer = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      _parametros(),
      completer.complete,
      (error) => completer.completeError(error.message),
    );
    return completer.future;
  }

  ConsentRequestParameters _parametros() {
    if (kReleaseMode || _dispositivoPrueba.isEmpty) {
      return ConsentRequestParameters();
    }
    return ConsentRequestParameters(
      consentDebugSettings: ConsentDebugSettings(
        debugGeography: DebugGeography.debugGeographyEea,
        testIdentifiers: [_dispositivoPrueba],
      ),
    );
  }

  Future<FormError?> _mostrarAvisoSiHaceFalta() {
    final completer = Completer<FormError?>();
    unawaited(ConsentForm.loadAndShowConsentFormIfRequired(completer.complete));
    return completer.future;
  }

  Future<void> _actualizarOpciones() async {
    final estado = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    muestraOpciones.value = estado == PrivacyOptionsRequirementStatus.required;
  }

  Future<void> _iniciarSiSePuede() async {
    if (!await ConsentInformation.instance.canRequestAds()) return;
    if (!_admobIniciado) {
      _admobIniciado = true;
      try {
        await MobileAds.instance.initialize();
      } catch (e) {
        debugPrint('MobileAds init falló: $e');
      }
    }
    puedePedirAnuncios.value = true;
  }
}
