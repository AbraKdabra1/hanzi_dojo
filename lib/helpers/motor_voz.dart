// ─────────────────────────────────────────────────────────────────────────────
// motor_voz.dart — Con qué voz del teléfono se lee el chino
//
// En Android la voz la pone un «motor» instalado: el de Google, el de Huawei,
// el de Samsung… Cada teléfono trae los suyos, y no todos hablan chino. Aquí:
//   · se elige cuál usar según lo que diga Ajustes › Voz ([FuenteVoz]);
//   · se comprueba que tenga chino y se deja configurado;
//   · se recuerda cuál no sonó, para no volver a esperarlo ([mudos]).
//
// Un motor puede aceptar una frase y no decir nada, o no contestar nunca (se
// vio en teléfonos sin Google). Por eso toda petición tiene un tope
// ([_pedir]): si se pasa, no se le pide nada más hasta que conteste, y la app
// sigue con sus grabaciones.
//
// En iPhone y en la web hay una sola voz, la del sistema: se representa con el
// motor '' y no se puede cambiar.
//
// Quién suena y cuándo se decide en widgets/boton_voz.dart (Voz).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../datos/registro_errores.dart';
import 'grabaciones.dart';

/// Quién lee las oraciones (Ajustes › Voz).
enum FuenteVoz {
  /// La grabación de la oración, si la tiene; si no, la voz del teléfono (si no
  /// habla chino o no suena, otra que tenga); y si ninguna sirve, palabra por
  /// palabra.
  automatica,

  /// Solo la que está elegida en los ajustes del teléfono.
  telefono,

  /// Solo la de Google, si está instalada.
  google,

  /// Nunca la voz del teléfono: las grabaciones de la app.
  grabaciones;

  /// ¿Se eligió a propósito una voz del teléfono?
  bool get delTelefono => this == telefono || this == google;

  static FuenteVoz desdeTexto(String? texto) =>
      values.firstWhere((f) => f.name == texto, orElse: () => automatica);
}

/// Cómo está la voz elegida.
enum EstadoVoz {
  /// Tiene chino y contesta.
  lista,

  /// No hay ningún motor (o no está el de Google).
  noInstalada,

  /// Hay motor, pero no habla chino.
  sinChino,

  /// Aceptó hablar y no sonó.
  muda,

  /// No contesta.
  sinRespuesta,

  /// Se eligieron las grabaciones.
  apagada,
}

class MotorVoz {
  MotorVoz._();

  static final FlutterTts tts = FlutterTts();

  static const google = 'com.google.android.tts';
  static const _idioma = 'zh-CN';

  /// Velocidad normal de la voz del teléfono con este complemento (Android y
  /// iOS cuentan distinto; 0.42 se oye un poco más lento que lo normal).
  static const _tasa = 0.42;

  /// Lo que se espera una respuesta y lo que tarda en arrancar otro motor.
  @visibleForTesting
  static var espera = const Duration(seconds: 3);
  @visibleForTesting
  static var esperaMotor = const Duration(seconds: 6);

  /// Solo en Android se puede elegir entre varios motores.
  static bool get conMotores => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static FuenteVoz _fuente = FuenteVoz.automatica;
  static FuenteVoz get fuente => _fuente;
  static set fuente(FuenteVoz nueva) {
    if (nueva == _fuente) return;
    _fuente = nueva;
    _olvidarPreparado();
  }

  /// Motores que no sonaron dos veces seguidas: no se usan hasta que se
  /// vuelvan a probar en Ajustes, o hasta la semana siguiente (se guardan entre
  /// sesiones: Repositorio.vocesMudas).
  static Set<String> mudos = {};
  static void Function(Set<String> mudos)? alCambiarMudos;

  static EstadoVoz _estado = EstadoVoz.sinRespuesta;

  static List<String> _instalados = const [];
  static String _porDefecto = '';

  /// El motor con el que está trabajando el complemento (null = el de fábrica,
  /// todavía no se ha preguntado cuál es; [_ninguno] = el último no arrancó).
  static String? _activo;
  static const _ninguno = '?';

  static Future<bool>? _preparado;

  /// La preparación más reciente, aunque ya no sirva: la siguiente la espera.
  static Future<bool> _preparando = Future.value(false);
  static int _fallas = 0;
  static double _velocidadPuesta = 1, _tonoPuesto = 1;

  /// Una petición se pasó del tope y todavía no contesta.
  static bool _colgado = false;

  /// Se le pidió una frase y no se la ha callado.
  static bool _hablando = false;

  /// ¿Está instalado el motor de Google? (Después de [revisar].)
  static bool get hayGoogle => _instalados.contains(google);

  /// El que está elegido en los ajustes del teléfono ('' si no se sabe).
  static String get porDefecto => _porDefecto;

  /// El que se está usando ('' si no se sabe, o en iPhone y web).
  static String get activo => _activo == null || _activo == _ninguno ? '' : _activo!;

  /// Cómo se llama un motor para quien usa la app.
  static String nombre(String motor) => switch (motor) {
        '' => '',
        google => 'Google',
        'com.samsung.SMT' => 'Samsung',
        'com.xiaomi.mibrain.speech' => 'Xiaomi',
        'com.svox.pico' => 'Pico',
        _ when motor.startsWith('com.huawei.') => 'Huawei',
        _ when motor.startsWith('com.hihonor.') => 'Honor',
        _ when motor.startsWith('com.iflytek.') => 'iFlytek',
        _ => motor,
      };

  /// Para los reportes: qué voz se eligió, cuál se usa y cómo está.
  static String get resumen => 'voz: ${[
        _fuente.name,
        if (activo.isNotEmpty) nombre(activo),
        if (_preparado != null) _estado.name,
      ].join(', ')}';

  static void _olvidarPreparado() {
    _preparado = null;
    _fallas = 0;
  }

  /// La última petición: van de una en una. Si se le pide cambiar de motor
  /// mientras otro arranca, flutter_tts contesta dos veces y Android cierra la
  /// app.
  static Future<void> _fila = Future.value();

  /// Le pide algo al motor sin quedarse esperando para siempre. Devuelve si
  /// contestó y qué (null si contestó con un error).
  static Future<(bool, Object?)> _pedir(Future<dynamic> Function() peticion, {Duration? tope}) {
    final respuesta = _fila.then((_) => _pedirYa(peticion, tope ?? espera));
    _fila = respuesta;
    return respuesta;
  }

  static Future<(bool, Object?)> _pedirYa(Future<dynamic> Function() peticion, Duration tope) {
    if (_colgado) return Future.value((false, null));
    var tarde = false;
    final respuesta = Future<Object?>.sync(peticion).then<(bool, Object?)>(
      (valor) => (true, valor),
      onError: (Object e) {
        debugPrint('Voz del teléfono: $e');
        return (true, null);
      },
    ).then((r) {
      if (tarde) {
        // Contestó al fin: se vuelve a revisar desde el principio.
        _colgado = false;
        _olvidarPreparado();
      }
      return r;
    });
    return respuesta.timeout(tope, onTimeout: () {
      tarde = true;
      _colgado = true;
      return (false, null);
    });
  }

  static bool _si(Object? valor) => valor == 1 || valor == true;

  /// Deja lista la voz elegida. false si no hay ninguna que sirva.
  static Future<bool> preparar() => _preparado ??= _preparando = _preparando.then((_) => _preparar());

  /// [preparar] y cómo quedó.
  static Future<EstadoVoz> revisar() async {
    await preparar();
    return _estado;
  }

  static Future<bool> _preparar() async {
    if (_fuente == FuenteVoz.grabaciones) {
      _estado = EstadoVoz.apagada;
      return false;
    }
    try {
      final candidatos = await _candidatos();
      for (final motor in candidatos) {
        final listo = await _usar(motor) && await _ponerChino();
        if (_colgado) break;
        if (listo) {
          _estado = EstadoVoz.lista;
          return true;
        }
        _estado = EstadoVoz.sinChino;
      }
    } catch (e, pila) {
      _estado = EstadoVoz.sinRespuesta;
      RegistroErrores.registrar('Voz del teléfono', e, pila);
    }
    if (_colgado) {
      _estado = EstadoVoz.sinRespuesta;
      RegistroErrores.registrar('Voz del teléfono', 'no contesta', StackTrace.empty);
    } else if (conMotores && _instalados.isEmpty && _estado == EstadoVoz.sinChino) {
      _estado = EstadoVoz.noInstalada;
    }
    return false;
  }

  /// Los motores que se pueden usar con la fuente elegida, en orden. Si no hay
  /// ninguno, deja dicho por qué en [_estado].
  static Future<List<String>> _candidatos() async {
    var orden = [''];
    if (conMotores) {
      final (contesto, lista) = await _pedir(() => tts.getEngines);
      if (!contesto) return const [];
      final (_, elegido) = await _pedir(() => tts.getDefaultEngine);
      _instalados = [if (lista is List) for (final m in lista) '$m'];
      _porDefecto = elegido is String ? elegido : '';
      _activo ??= _porDefecto;
      orden = switch (_fuente) {
        FuenteVoz.google => [if (hayGoogle) google],
        FuenteVoz.telefono => [_porDefecto],
        // Sin repetir: el del teléfono, el de Google y cualquier otro.
        _ => {_porDefecto, if (hayGoogle) google, ..._instalados}.toList(),
      };
    }
    _estado = orden.isEmpty ? EstadoVoz.noInstalada : EstadoVoz.muda;
    return [for (final m in orden) if (!mudos.contains(m)) m];
  }

  static Future<bool> _usar(String motor) async {
    if (!conMotores || motor == _activo) return true;
    final (_, listo) = await _pedir(() async {
      await tts.setEngine(motor);
      return 1;
    }, tope: esperaMotor);
    _activo = _si(listo) ? motor : _ninguno;
    return _si(listo);
  }

  static Future<bool> _ponerChino() async {
    final (_, disponible) = await _pedir(() => tts.isLanguageAvailable(_idioma));
    if (disponible != true) return false;
    if (Grabaciones.enIos) {
      // Que suene aunque el interruptor de silencio esté puesto.
      await _pedir(() => tts.setSharedInstance(true));
      await _pedir(() => tts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playback,
            [IosTextToSpeechAudioCategoryOptions.duckOthers],
            IosTextToSpeechAudioMode.spokenAudio,
          ));
    }
    final (_, puesto) = await _pedir(() => tts.setLanguage(_idioma));
    if (!_si(puesto)) return false;
    await _pedir(() => tts.setSpeechRate(_tasa));
    await _pedir(() => tts.setPitch(1.0));
    await _pedir(() => tts.setVolume(1.0));
    _velocidadPuesta = _tonoPuesto = 1;
    return !_colgado;
  }

  /// Justo antes de hablar. Android puede cerrar el motor cuando no se usa: al
  /// volver a abrirse se le olvida el idioma y leería el chino con la voz en
  /// español, o sea, nada. Si ya no lo acepta, se prepara otra vez.
  static Future<bool> listaParaHablar() async {
    if (!await preparar()) return false;
    if (!conMotores) return true;
    final (_, puesto) = await _pedir(() => tts.setLanguage(_idioma));
    if (_si(puesto)) return true;
    if (!_colgado) _activo = _ninguno;
    _olvidarPreparado();
    return preparar();
  }

  static Future<void> ajustar(double rapidez, [double tono = 1]) async {
    if (_tonoPuesto != tono) {
      await _pedir(() => tts.setPitch(tono));
      _tonoPuesto = tono;
    }
    if (_velocidadPuesta == rapidez) return;
    await _pedir(() => tts.setSpeechRate(_tasa * rapidez));
    _velocidadPuesta = rapidez;
  }

  /// true si aceptó la frase (todavía no quiere decir que suene).
  static Future<bool> hablar(String texto) async {
    _hablando = true;
    final (contesto, acepto) = await _pedir(() => tts.speak(texto));
    // Si contesta más tarde, que no hable a destiempo: esto queda formado
    // detrás de la frase.
    if (!contesto) unawaited(tts.stop().catchError((Object _) => null));
    return _si(acepto);
  }

  static Future<void> callar() async {
    if (!_hablando) return; // sin esperar a que el motor termine de arrancar
    _hablando = false;
    await _pedir(tts.stop, tope: const Duration(seconds: 1));
  }

  static void sono() => _fallas = 0;

  /// La voz no sonó. A la segunda vez seguida (o a la primera, si
  /// [definitivo]) ya no se usa: se pasa a la siguiente o a las grabaciones.
  static void callo(String motivo, {bool definitivo = false}) {
    final motor = activo;
    RegistroErrores.registrar(
        'Voz del teléfono', motor.isEmpty ? motivo : '$motivo (${nombre(motor)})', StackTrace.empty);
    if (++_fallas < 2 && !definitivo) return;
    mudos = {...mudos, motor};
    alCambiarMudos?.call(mudos);
    _olvidarPreparado();
    _estado = EstadoVoz.muda;
  }

  /// Antes de probar la voz elegida: olvida que no sonó y vuelve a buscar qué
  /// motores hay (quizá se acaba de instalar uno).
  static void otraOportunidad() {
    if (mudos.isNotEmpty) {
      mudos = switch (_fuente) {
        FuenteVoz.google => {...mudos}..remove(google),
        FuenteVoz.telefono => {...mudos}..remove(_porDefecto),
        _ => {},
      };
      alCambiarMudos?.call(mudos);
    }
    _olvidarPreparado();
  }

  /// Solo para las pruebas automáticas: como recién abierta la app.
  static void reiniciar() {
    _fuente = FuenteVoz.automatica;
    mudos = {};
    alCambiarMudos = null;
    _instalados = const [];
    _porDefecto = '';
    _activo = null;
    _colgado = _hablando = false;
    _estado = EstadoVoz.sinRespuesta;
    _fila = Future.value();
    _preparando = Future.value(false);
    _olvidarPreparado();
  }
}
