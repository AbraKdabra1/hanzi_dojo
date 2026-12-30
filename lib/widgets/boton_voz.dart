// ─────────────────────────────────────────────────────────────────────────────
// boton_voz.dart — Botón para escuchar la pronunciación
//
// Dos fuentes de sonido:
//   1. Grabaciones de hablantes nativos que trae la app (assets/audio/, ver
//      datos/audio.dart). Funcionan en cualquier teléfono, sin internet.
//      Las oraciones y los textos de la app vienen además completos, dichos de corrido por una
//      voz sintética de mujer o de hombre (herramientas_datos/voz/).
//   2. La voz del teléfono (texto a voz, zh-CN). Suena más natural que ir
//      palabra por palabra, pero muchos teléfonos no la tienen (p. ej. los
//      Huawei sin Google) o falla. Cuál se usa se elige en Ajustes › Voz (ver
//      helpers/motor_voz.dart).
//
// Regla: caracteres y palabras → grabaciones. Oraciones → la suya, si la tiene;
// si no, la voz del teléfono; y si no funciona, grabaciones palabra por palabra.
// Si en Ajustes se eligió una voz del teléfono, esa va primero. Que acepte la
// frase no basta: si no empieza a hablar, o termina en un instante, suenan las
// grabaciones. Si no hay ninguna de las dos, el botón lo dice en vez de
// quedarse callado.
//
// Leer en voz alta (Leer, párrafo por párrafo): igual, con la voz del teléfono
// si la hay (suena natural, de corrido), resaltando lo que dice si el motor lo
// informa; si no, con las grabaciones. Pausa, velocidad y detener funcionan con
// las dos.
//
// Velocidad: Voz.velocidad, de 0.6× a 1.5×. Se elige con el botón «1×» de arriba
// o en Ajustes › Voz (widgets/velocidad_voz.dart), también mientras suena. Los
// ejercicios tienen además un botón 慢 para repetir algo más despacio, y Leer
// tiene su propia velocidad.
//
// Varias grabaciones seguidas (una oración, un párrafo) se tocan como UNA lista
// de reproducción: el reproductor encadena una con otra. Las grabaciones ya
// vienen recortadas con un margen corto y fundidos suaves (preparar_audio.py),
// así que entre palabra y palabra queda una pausa mínima natural y sin
// chasquidos. Los caracteres sueltos suenan con su propia grabación cuando se
// puede (assets/audio/lecturas.txt): así no se salta de una voz a otra.
//
// Márgenes (en la app): cada reproducción empieza con un silencio corto y
// termina con otro. Muchos teléfonos tardan un instante en «despertar» la
// bocina y se comían el inicio de la grabación, y algunos (varios Huawei) dan
// por terminado el audio un poco antes de tiempo y cortaban el final.
//
// En la web, las grabaciones suenan en el reproductor que index.html
// desbloquea en el primer toque (plataforma/reproductor.dart): Safari de
// iPhone no deja empezar un audio fuera de un toque.
//
// Batería: el reproductor se detiene (y suelta el decodificador) al terminar.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';

import '../datos/audio.dart';
import '../datos/registro_errores.dart';
import '../helpers/grabaciones.dart';
import '../helpers/motor_voz.dart';
import '../plataforma/reproductor.dart';
import '../tema.dart';
import '../idioma.dart';

enum ResultadoVoz { grabacion, vozDelTelefono, sinSonido }

/// Motor de voz compartido por toda la app.
class Voz {
  Voz._();

  static AudioPlayer? _reproductor;
  static Future<(Set<String>, Set<String>)>? _listas;

  /// Cada toque nuevo interrumpe al anterior.
  static int _turno = 0;

  /// La velocidad elegida para toda la app (1 = normal).
  static final ritmo = ValueNotifier<double>(1);
  static double get velocidad => ritmo.value;

  /// La cambia también para lo que esté sonando.
  static Future<void> elegirVelocidad(double v) async {
    ritmo.value = v;
    if (!desactivada) await cambiarVelocidad(v);
  }

  /// Velocidad del botón 慢 (lento) de los ejercicios: siempre más despacio que
  /// la elegida.
  static double get velocidadLenta => max(0.5, min(0.7, velocidad * 0.75));

  /// Solo para las pruebas automáticas: no se intenta sonar nada (en la
  /// computadora no hay reproductor de audio).
  static bool desactivada = false;

  // Estado de la lectura con la voz del teléfono (ver _leerConTelefono).
  static bool _leyendoConTelefono = false;
  static bool _telefonoPausado = false;
  static bool _telefonoReiniciar = false;
  static double _rapidezLectura = 1.0;
  static Completer<void>? _finFrase;
  static DateTime _inicioFrase = DateTime(2000);

  /// Se completa cuando el motor avisa que empezó a hablar la frase actual.
  static Completer<void> _arranque = Completer<void>();

  /// El motor avisó un error con la frase actual.
  static bool _errorFrase = false;

  /// Cuándo avisó que empezaba y cuánto duró (null si no ha avisado).
  static DateTime? _inicioSonido;
  static Duration? _duracionFrase;

  /// La voz del teléfono no avisa cuándo empieza ni cuándo termina (pasa en
  /// algunos motores y en el simulador de iPhone): sin esos avisos no se
  /// puede leer de corrido, así que Leer usa las grabaciones en esta sesión.
  /// También si empezó y se quedó callada a media frase.
  static bool _lecturaSinAvisos = false;

  /// Lo que se le da de más a cada palabra antes de creer que la voz del
  /// teléfono se quedó callada.
  static const _silencioDeMasMs = 2500;

  /// Lo que se espera a que la voz del teléfono empiece a hablar.
  @visibleForTesting
  static var esperaArranque = const Duration(milliseconds: 2500);

  /// Lo que tarda por lo menos un carácter dicho de verdad (lo normal son unos
  /// 250 ms). Un motor sin la voz en chino descargada «termina» al instante,
  /// sin haber dicho nada.
  static const _minimoPorCaracterMs = 60;

  /// Solo para las pruebas automáticas: en vez de sonar, recibe las
  /// grabaciones que tocarían.
  @visibleForTesting
  static Future<bool> Function(List<Clip> clips, void Function(int indice)? alCambiar)? grabacionesDePrueba;

  /// Solo para las pruebas automáticas: como recién abierta la app.
  @visibleForTesting
  static void olvidarVozDelTelefono() {
    MotorVoz.reiniciar();
    _lecturaSinAvisos = false;
  }

  static AudioPlayer get _audio => _reproductor ??= AudioPlayer();

  /// Caracteres con grabación propia y su sílaba (ver Audio.leerLecturas).
  static Future<Map<String, String>>? _lecturas;

  static Future<Map<String, String>> _cargarLecturas() => _lecturas ??= rootBundle
      .loadString('assets/audio/lecturas.txt')
      .then(Audio.leerLecturas)
      .catchError((Object _) => <String, String>{});

  /// Oraciones grabadas de corrido (ver Audio.leerOraciones).
  static Future<Map<String, String>>? _oraciones;

  /// [texto] con sus oraciones grabadas, o null si no las tiene todas.
  static Future<List<Clip>?> _deCorrido(String texto) async {
    final oraciones = await (_oraciones ??= rootBundle
        .loadString('assets/audio/oraciones.txt')
        .then(Audio.leerOraciones)
        .catchError((Object _) => <String, String>{}));
    return Audio.enOraciones(texto, oraciones);
  }

  /// Para las pausas de la puntuación dentro de una lista de reproducción.
  static const _silencio = 'assets/sonidos/silencio.opus';

  /// Silencio antes y después de cada reproducción en la app (ver arriba).
  static const margenAntesMs = 150;
  static const margenDespuesMs = 250;

  /// Cómo suena cada carácter suelto (ver Audio.leerLecturas).
  static Future<Map<String, String>> lecturas() => _cargarLecturas();

  /// Palabras y sílabas grabadas: (palabras, sílabas).
  static Future<(Set<String>, Set<String>)> listas() => _cargarListas();

  /// Palabras y sílabas grabadas (se leen una sola vez).
  static Future<(Set<String>, Set<String>)> _cargarListas() => _listas ??= () async {
        Set<String> leer(String texto) => {
              for (final l in texto.split('\n'))
                if (l.trim().isNotEmpty) l.trim(),
            };
        final palabras = leer(await rootBundle.loadString('assets/audio/palabras.txt'));
        final silabas = leer(await rootBundle.loadString('assets/audio/silabas.txt'));
        return (palabras, silabas);
      }();

  /// Elige quién lee las oraciones (Ajustes › Voz).
  static void elegir(FuenteVoz fuente) {
    MotorVoz.fuente = fuente;
    _lecturaSinAvisos = false;
  }

  /// Cómo está la voz elegida en Ajustes › Voz.
  static Future<EstadoVoz> estado() => desactivada ? Future.value(EstadoVoz.lista) : MotorVoz.revisar();

  static void _terminoFrase({bool cancelada = false}) {
    final fin = _finFrase;
    // El aviso de que se detuvo la frase ANTERIOR puede llegar tarde, cuando
    // la nueva ya empezó: lo que llega en los primeros instantes se ignora
    // (en la web no se distingue de haber terminado).
    if ((cancelada || kIsWeb) && DateTime.now().difference(_inicioFrase) < const Duration(milliseconds: 180)) return;
    if (fin != null && !fin.isCompleted) {
      _duracionFrase = DateTime.now().difference(_inicioSonido ?? _inicioFrase);
      fin.complete();
    }
  }

  /// Le pide [texto] a la voz del teléfono, ya preparada. false si no lo
  /// aceptó. Lo que pase después llega a [_arranque], [_finFrase] y
  /// [_errorFrase].
  static Future<bool> _pedirFrase(String texto) {
    MotorVoz.tts
      ..setStartHandler(() {
        if (_arranque.isCompleted) return;
        _inicioSonido = DateTime.now();
        _arranque.complete();
      })
      ..setCompletionHandler(_terminoFrase)
      ..setCancelHandler(() => _terminoFrase(cancelada: true))
      ..setErrorHandler((mensaje) {
        debugPrint('Voz del teléfono: $mensaje');
        _errorFrase = true;
        final fin = _finFrase;
        if (fin != null && !fin.isCompleted) fin.complete();
      });
    _finFrase = Completer<void>();
    _arranque = Completer<void>();
    _errorFrase = false;
    _inicioSonido = _duracionFrase = null;
    _inicioFrase = DateTime.now();
    return MotorVoz.hablar(texto);
  }

  /// ¿Terminó la frase actual sin que diera tiempo de decir [texto]?
  static bool _terminoAlInstante(String texto, double rapidez) {
    final duracion = _duracionFrase;
    return duracion != null && duracion < _loMinimo(texto, rapidez);
  }

  static Duration _loMinimo(String texto, double rapidez) =>
      Duration(milliseconds: (texto.runes.where(Audio.esHan).length * _minimoPorCaracterMs / rapidez).round());

  /// Dice [texto] con la voz del teléfono y vuelve en cuanto se sabe que
  /// suena. false si no hay voz o no sonó (hay que usar las grabaciones); true
  /// también si otro sonido la interrumpió. [definitivo]: ver MotorVoz.callo.
  static Future<bool> _decirConTelefono(String texto, int turno, double rapidez, {bool definitivo = false}) async {
    if (!await MotorVoz.listaParaHablar()) return false;
    if (turno != _turno) return true;
    await MotorVoz.ajustar(rapidez);
    if (turno != _turno) return true;
    final acepto = await _pedirFrase(texto);
    if (turno != _turno) return true;
    if (!acepto) {
      MotorVoz.callo('no aceptó la frase', definitivo: definitivo);
      return false;
    }
    final fin = _finFrase!.future;
    await Future.any([_arranque.future, fin, Future<void>.delayed(esperaArranque)]);
    if (turno != _turno) return true;
    if (_arranque.isCompleted) {
      await Future.any([fin, Future<void>.delayed(_loMinimo(texto, rapidez))]);
      if (turno != _turno) return true;
    }
    String? motivo;
    if (_errorFrase) {
      motivo = 'avisó un error';
    } else if (_terminoAlInstante(texto, rapidez)) {
      motivo = 'terminó sin haber hablado';
    } else if (!_arranque.isCompleted && _duracionFrase == null) {
      motivo = 'no empezó a hablar';
    }
    if (motivo == null) {
      MotorVoz.sono();
      return true;
    }
    await MotorVoz.callar();
    if (turno != _turno) return true;
    MotorVoz.callo(motivo, definitivo: definitivo);
    return false;
  }

  /// Pronuncia [texto]. [pinyin] (opcional) trae una sílaba por runa y
  /// sirve para leer bien los caracteres de varias lecturas (长 de 长大).
  /// Termina cuando acaba de sonar (con grabaciones) o en cuanto empieza
  /// (con la voz del teléfono).
  ///
  /// [probando]: el botón Probar de Ajustes › Voz. Usa la voz elegida aunque
  /// haya grabaciones; la que no suene se descarta de una vez y se intenta con
  /// la siguiente.
  ///
  /// [pinyinPorPalabras] es la alternativa cuando el pinyin viene escrito por
  /// palabras ('wǒ xǐhuan…', como en las oraciones de ejemplo).
  static Future<ResultadoVoz> decir(String texto,
      {List<String>? pinyin, String? pinyinPorPalabras, double? rapidez, bool probando = false}) async {
    if (desactivada) return ResultadoVoz.sinSonido;
    final v = rapidez ?? velocidad;
    final turno = ++_turno;
    await _detenerSonido();
    try {
      final (palabras, silabas) = await _cargarListas();
      final alineado = pinyin ??
          (pinyinPorPalabras == null ? null : Audio.alinearPinyin(texto, pinyinPorPalabras, silabas));
      final plan = Audio.planDeLectura(texto,
          pinyin: alineado, palabras: palabras, silabas: silabas, lecturas: await _cargarLecturas());
      final esOracion = plan.grabaciones > 2;
      final grabacionCompleta = plan.completo && !esOracion;
      // Lo que una persona dice completo (谢谢！) se queda como está.
      final deCorrido = plan.completo && plan.grabaciones == 1 ? null : await _deCorrido(texto);
      final primeroElTelefono = deCorrido == null || MotorVoz.fuente.delTelefono;

      if (probando) {
        MotorVoz.otraOportunidad();
        _lecturaSinAvisos = false;
        while (await MotorVoz.preparar()) {
          if (await _decirConTelefono(texto, turno, v, definitivo: true)) return ResultadoVoz.vozDelTelefono;
        }
      } else if (!grabacionCompleta && primeroElTelefono && await _decirConTelefono(texto, turno, v)) {
        return ResultadoVoz.vozDelTelefono;
      }
      if (turno != _turno) return ResultadoVoz.vozDelTelefono; // la interrumpió otro sonido
      if (deCorrido == null && plan.grabaciones == 0) return ResultadoVoz.sinSonido;
      await _tocar(deCorrido ?? plan.clips, turno, v);
      return ResultadoVoz.grabacion;
    } catch (e, pila) {
      debugPrint('Voz: no se pudo leer "$texto": $e');
      RegistroErrores.registrar('Voz', e, pila);
      return ResultadoVoz.sinSonido;
    }
  }

  /// Lee en voz alta [texto] (un párrafo) y avisa con [alSonar] qué runas
  /// [inicio, fin) suenan en cada momento; al terminar avisa (-1, -1).
  /// Con las oraciones grabadas si las tiene (entonces avisa oración por
  /// oración); si no, con la voz del teléfono (la elegida en Ajustes › Voz); y
  /// si no la hay, palabra por palabra. Devuelve false si se interrumpió (otro sonido,
  /// detener()).
  ///
  /// [tono]: más grave (menos de 1) o más agudo, para distinguir a quienes
  /// hablan en un diálogo; solo con la voz del teléfono.
  static Future<bool> leerResaltando(
    String texto, {
    List<String>? pinyin,
    required void Function(int inicio, int fin) alSonar,
    double? rapidez,
    double tono = 1,
  }) async {
    if (desactivada) return false;
    final turno = ++_turno;
    await _detenerSonido();
    try {
      var desde = 0; // la runa donde empiezan las grabaciones
      final deCorrido = await _deCorrido(texto);
      if (turno != _turno) return false;
      final primeroElTelefono = deCorrido == null || MotorVoz.fuente.delTelefono;
      if (primeroElTelefono && !_lecturaSinAvisos && await MotorVoz.listaParaHablar() && turno == _turno) {
        final (leido, hasta) = await _leerConTelefono(texto, turno, rapidez ?? velocidad, alSonar, tono);
        if (leido != null) return leido;
        // No arrancó o se quedó callada: con las grabaciones, desde donde iba.
        desde = hasta;
      }
      final (palabras, silabas) = await _cargarListas();
      final plan = Audio.planDeLectura(texto,
          pinyin: pinyin, palabras: palabras, silabas: silabas, lecturas: await _cargarLecturas());
      // Al seguir después del teléfono, desde el principio de la oración que iba.
      final todos = deCorrido ?? plan.clips;
      final clips = desde == 0 ? todos : todos.skipWhile((c) => c.fin <= desde).toList();
      return await _reproducir(clips, turno, rapidez ?? velocidad, alCambiar: (k) {
        final clip = clips[k];
        if (!clip.esPausa) alSonar(clip.inicio, clip.fin);
      });
    } catch (e, pila) {
      RegistroErrores.registrar('Voz (leer en voz alta)', e, pila);
      return false;
    } finally {
      alSonar(-1, -1);
    }
  }

  /// Lee [texto] con la voz del teléfono. true al terminar, false si lo
  /// interrumpieron, null si no pudo empezar o se quedó callada: hay que
  /// seguir con las grabaciones desde la runa que devuelve.
  ///
  /// La voz del teléfono no tiene "pausa" en todos los motores: pausar la
  /// detiene y reanudar vuelve a empezar desde la palabra que iba. Igual al
  /// cambiar la velocidad.
  static Future<(bool?, int)> _leerConTelefono(
      String texto, int turno, double rapidez, void Function(int, int) alSonar, double tono) async {
    // Posición en UTF-16 (como la informa el motor) → posición en runas.
    final runaDe = <int>[];
    var runa = 0;
    for (final r in texto.runes) {
      runaDe.add(runa);
      if (r > 0xFFFF) runaDe.add(runa);
      runa++;
    }
    runaDe.add(runa);
    int aRuna(int i) => runaDe[i.clamp(0, runaDe.length - 1)];

    var desde = 0; // dónde empieza lo que se le pide decir
    var ultimo = 0, finUltimo = 0; // la palabra que va diciendo
    var ultimoAviso = DateTime.now();
    _leyendoConTelefono = true;
    _telefonoPausado = false;
    _telefonoReiniciar = false;
    _rapidezLectura = rapidez;
    var sono = false;
    MotorVoz.tts.setProgressHandler((frase, inicio, fin, palabra) {
      if (turno != _turno || !_leyendoConTelefono) return;
      sono = true;
      ultimo = desde + inicio;
      finUltimo = desde + fin;
      ultimoAviso = DateTime.now();
      alSonar(aRuna(desde + inicio), aRuna(desde + fin));
    });
    try {
      while (turno == _turno) {
        await MotorVoz.ajustar(_rapidezLectura, tono);
        final resto = texto.substring(desde);
        if (resto.trim().isEmpty) return (true, 0);
        var avisoPalabras = false;
        final antes = ultimoAviso;
        if (!await _pedirFrase(resto)) {
          if (turno != _turno) return (false, 0);
          MotorVoz.callo('no aceptó la frase');
          return (null, aRuna(desde));
        }
        final fin = _finFrase!;
        // Si en unos segundos no avisa ni que empezó, este motor no sirve para
        // leer de corrido (no se sabría cuándo seguir): con las grabaciones.
        final avisoATiempo = await Future.any([
          fin.future.then((_) => true),
          _arranque.future.then((_) => true),
          Future<bool>.delayed(esperaArranque, () => false),
        ]);
        if (!avisoATiempo && !sono && turno == _turno && !_telefonoPausado) {
          _lecturaSinAvisos = true;
          await MotorVoz.callar();
          MotorVoz.callo('no empezó a hablar');
          return (null, aRuna(desde));
        }
        // Termina (o lo detienen); por si el motor no avisa, un tope generoso.
        // Si venía avisando palabra por palabra y de pronto no dice nada, se
        // quedó callada: no se espera el tope.
        final tope = DateTime.now().add(Duration(milliseconds: 4000 + (resto.length * 700 / _rapidezLectura).round()));
        var callada = false;
        while (!fin.isCompleted && turno == _turno && !_telefonoPausado && !_telefonoReiniciar) {
          await Future.any([fin.future, Future<void>.delayed(const Duration(milliseconds: 150))]);
          final ahora = DateTime.now();
          if (fin.isCompleted || ahora.isAfter(tope)) break;
          avisoPalabras = avisoPalabras || ultimoAviso != antes;
          final palabra = _silencioDeMasMs + ((finUltimo - ultimo) * 700 / _rapidezLectura).round();
          if (avisoPalabras && ahora.difference(ultimoAviso).inMilliseconds > palabra) {
            callada = true;
            break;
          }
        }
        if (turno != _turno) return (false, 0);
        // Avisó un error, o «terminó» sin que diera tiempo de decir nada.
        final alInstante =
            !sono && !_telefonoPausado && !_telefonoReiniciar && _terminoAlInstante(resto, _rapidezLectura);
        if (_errorFrase || alInstante) {
          MotorVoz.callo(_errorFrase ? 'avisó un error' : 'terminó sin haber hablado');
          return (null, aRuna(sono ? ultimo : desde));
        }
        if (callada && !_telefonoPausado && !_telefonoReiniciar) {
          _lecturaSinAvisos = true;
          await MotorVoz.callar();
          if (turno != _turno) return (false, 0);
          // Ya había dicho la última palabra: solo le faltó avisar.
          final falta = texto.substring(finUltimo.clamp(0, texto.length));
          if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(falta)) return (true, 0);
          return (null, aRuna(ultimo));
        }
        if (_telefonoPausado) {
          while (_telefonoPausado && turno == _turno) {
            await Future<void>.delayed(const Duration(milliseconds: 120));
          }
          desde = ultimo;
          continue;
        }
        if (_telefonoReiniciar) {
          _telefonoReiniciar = false;
          desde = ultimo;
          continue;
        }
        MotorVoz.sono();
        return (true, 0);
      }
      return (false, 0);
    } finally {
      _leyendoConTelefono = false;
      _telefonoPausado = false;
      _finFrase = null;
      MotorVoz.tts.setProgressHandler((frase, inicio, fin, palabra) {});
    }
  }

  /// Pausa lo que suena (la lectura en voz alta sigue donde iba con
  /// [reanudar]).
  static Future<void> pausar() async {
    if (_leyendoConTelefono) {
      _telefonoPausado = true;
      await MotorVoz.callar();
      return;
    }
    if (kIsWeb) {
      ReproductorWeb.pausar();
      return;
    }
    await _reproductor?.pause();
  }

  static void reanudar() {
    if (_leyendoConTelefono) {
      _telefonoPausado = false;
      return;
    }
    if (kIsWeb) {
      ReproductorWeb.reanudar();
      return;
    }
    final audio = _reproductor;
    if (audio != null && !audio.playing) unawaited(audio.play().catchError((Object _) {}));
  }

  /// Cambia la velocidad de lo que está sonando (la voz del teléfono vuelve a
  /// empezar desde la palabra que iba, ya con la nueva velocidad).
  static Future<void> cambiarVelocidad(double rapidez) async {
    if (_leyendoConTelefono) {
      _rapidezLectura = rapidez;
      if (!_telefonoPausado) {
        _telefonoReiniciar = true;
        await MotorVoz.callar();
      }
      return;
    }
    if (kIsWeb) {
      ReproductorWeb.velocidad(rapidez);
      return;
    }
    await _reproductor?.setSpeed(rapidez);
  }

  /// Toca exactamente estas grabaciones (los ejercicios: una sílaba o una
  /// palabra concreta, sin pasar por la voz del teléfono). false si falló.
  static Future<bool> tocar(List<Clip> clips, {double? rapidez}) async {
    if (desactivada) return false;
    final turno = ++_turno;
    await _detenerSonido();
    try {
      await _tocar(clips, turno, rapidez ?? velocidad);
      return true;
    } catch (e, pila) {
      RegistroErrores.registrar('Voz', e, pila);
      return false;
    }
  }

  static Future<void> _tocar(List<Clip> clips, int turno, double rapidez) async {
    await _reproducir(clips, turno, rapidez);
  }

  /// Toca [clips] de corrido y termina cuando acaban de sonar (true) o si
  /// algo lo interrumpe (false). [alCambiar] avisa qué clip empieza.
  static Future<bool> _reproducir(List<Clip> clips, int turno, double rapidez,
      {void Function(int indice)? alCambiar}) async {
    final grabaciones = clips.where((c) => !c.esPausa).length;
    if (grabaciones == 0) return true;
    if (grabacionesDePrueba != null) return grabacionesDePrueba!(clips, alCambiar);
    if (kIsWeb) return _reproducirWeb(clips, turno, rapidez, alCambiar: alCambiar);
    final audio = _audio;
    StreamSubscription<int?>? avisos;
    try {
      try {
        // Con un silencio antes y otro después (ver «Márgenes» arriba): el
        // índice k de la lista es el clip k - 1.
        final fuentes = [
          await _pausa(margenAntesMs),
          ...await _fuentes(clips),
          await _pausa(margenDespuesMs),
        ];
        if (turno != _turno) return false;
        await audio.stop(); // play() no hace nada si el reproductor sigue "tocando"
        await audio.setSpeed(rapidez);
        await audio.setAudioSources(fuentes);
      } catch (e, pila) {
        if (turno != _turno) return false; // la interrumpió otro sonido
        // Si la lista no se pudo armar, una por una.
        RegistroErrores.registrar('Voz (lista de reproducción)', e, pila);
        return await _reproducirUnaPorUna(clips, turno, rapidez, alCambiar: alCambiar);
      }
      if (turno != _turno) return false;
      if (alCambiar != null) {
        avisos = audio.currentIndexStream.distinct().listen((k) {
          final clip = k == null ? -1 : k - 1;
          if (clip >= 0 && clip < clips.length && turno == _turno) alCambiar(clip);
        });
      }
      await _tocarHastaElFinal(audio);
      return turno == _turno;
    } finally {
      await avisos?.cancel();
      // Al terminar se suelta el decodificador (ahorra batería y memoria).
      if (turno == _turno) await audio.stop();
    }
  }

  /// En la web: [clips] en el reproductor desbloqueado (ver
  /// plataforma/reproductor.dart). Si el navegador no deja sonar, lanza el
  /// error (queda en el informe de errores).
  static Future<bool> _reproducirWeb(List<Clip> clips, int turno, double rapidez,
      {void Function(int indice)? alCambiar}) async {
    final pistas = <Pista>[
      for (final clip in clips)
        clip.esPausa ? (url: null, pausaMs: clip.pausaMs) : (url: await Grabaciones.urlWeb(clip.ruta), pausaMs: 0),
    ];
    if (turno != _turno) return false;
    final sono = await ReproductorWeb.tocar(pistas, rapidez: rapidez, alCambiar: (k) {
      if (turno == _turno) alCambiar?.call(k);
    });
    return sono && turno == _turno;
  }

  /// Plan B de [_reproducir]: cada grabación por separado.
  static Future<bool> _reproducirUnaPorUna(List<Clip> clips, int turno, double rapidez,
      {void Function(int indice)? alCambiar}) async {
    final audio = _audio;
    await audio.setSpeed(rapidez);
    for (var k = 0; k < clips.length; k++) {
      if (turno != _turno) return false;
      final clip = clips[k];
      if (clip.esPausa) {
        await Future<void>.delayed(Duration(milliseconds: (clip.pausaMs / rapidez).round()));
        continue;
      }
      await audio.stop();
      await Grabaciones.cargar(audio, clip.ruta);
      if (turno != _turno) return false;
      alCambiar?.call(k);
      await _tocarHastaElFinal(audio);
    }
    return turno == _turno;
  }

  /// Toca lo cargado y espera a que termine o a que lo detengan (una pausa
  /// sigue esperando: [reanudar] continúa).
  static Future<void> _tocarHastaElFinal(AudioPlayer audio) async {
    final fin = audio.processingStateStream
        .firstWhere((s) => s == ProcessingState.completed || s == ProcessingState.idle);
    unawaited(audio.play().catchError((Object e, StackTrace pila) {
      // Antes se callaba: así queda en el informe de errores.
      RegistroErrores.registrar('Voz (reproducir)', e, pila);
    }));
    await fin;
  }

  /// [clips] como fuentes para una lista de reproducción. Las pausas son un
  /// trozo de silencio de la duración pedida.
  static Future<List<AudioSource>> _fuentes(List<Clip> clips) async {
    final fuentes = <AudioSource>[];
    for (final clip in clips) {
      fuentes.add(clip.esPausa ? await _pausa(clip.pausaMs) : await Grabaciones.fuente(clip.ruta));
    }
    return fuentes;
  }

  /// Un trozo de silencio de [ms] (cada pausa con su propia fuente: una
  /// misma no puede estar dos veces en la lista).
  static Future<AudioSource> _pausa(int ms) async => ClippingAudioSource(
        child: await Grabaciones.fuente(_silencio),
        end: Duration(milliseconds: ms.clamp(1, 1000)),
      );

  static Future<void> _detenerSonido() async {
    if (kIsWeb) ReproductorWeb.detener();
    await _reproductor?.stop();
    await MotorVoz.callar();
  }

  /// Calla lo que esté sonando (al salir de una pantalla, por ejemplo).
  static Future<void> detener() async {
    _turno++;
    await _detenerSonido();
  }
}

class BotonVoz extends StatefulWidget {
  const BotonVoz({super.key, required this.texto, this.pinyin, this.pinyinPorPalabras, this.tamano = 20, this.rapidez});

  /// Texto en chino que se va a leer.
  final String texto;

  /// Una sílaba de pinyin por carácter de [texto] (opcional): con ella cada
  /// carácter suelto se lee con su lectura en ESE texto.
  final List<String>? pinyin;

  /// Alternativa a [pinyin] cuando viene escrito por palabras ('wǒ xǐhuan…').
  final String? pinyinPorPalabras;
  final double tamano;

  /// Velocidad (null = la de Ajustes). Leer usa la suya.
  final double? rapidez;

  @override
  State<BotonVoz> createState() => _BotonVozState();
}

class _BotonVozState extends State<BotonVoz> {
  bool _activo = false;

  /// [lento]: mantener presionado el botón lo repite más despacio.
  Future<void> _hablar({bool lento = false}) async {
    setState(() => _activo = true);
    final inicio = DateTime.now();
    final resultado = await Voz.decir(widget.texto,
        pinyin: widget.pinyin,
        pinyinPorPalabras: widget.pinyinPorPalabras,
        rapidez: lento ? Voz.velocidadLenta : widget.rapidez);
    if (resultado == ResultadoVoz.sinSonido && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(tr('No hay grabación de esto y no sonó ninguna voz en chino. Puedes elegir otra en Ajustes › Voz.')),
      ));
    }
    // El resaltado dura al menos un momento (la voz del teléfono no avisa
    // de forma confiable cuándo termina).
    final transcurrido = DateTime.now().difference(inicio);
    const minimo = Duration(milliseconds: 900);
    if (transcurrido < minimo) await Future<void>.delayed(minimo - transcurrido);
    if (mounted) setState(() => _activo = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Semantics(
      button: true,
      label: tr('Escuchar pronunciación (mantén presionado para oírla lento)'),
      child: GestureDetector(
        onTap: _hablar,
        onLongPress: () => _hablar(lento: true),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 64,
          height: 38,
          decoration: BoxDecoration(
            color: _activo ? c.acento.withValues(alpha: 0.13) : c.separador,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _activo ? c.acento.withValues(alpha: 0.35) : c.bordeTarjeta,
              width: 1.2,
            ),
          ),
          child: Icon(
            _activo ? Icons.volume_up_rounded : Icons.volume_up_outlined,
            color: _activo ? c.acento : c.icono,
            size: widget.tamano,
          ),
        ),
      ),
    );
  }
}
