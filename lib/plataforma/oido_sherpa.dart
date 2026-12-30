// ─────────────────────────────────────────────────────────────────────────────
// oido_sherpa.dart — Los dos modelos, en Android y iPhone (ver oido.dart)
//
// Trabajan en otro hilo (Isolate) para que la pantalla no se trabe. Los modelos
// se leen de un archivo, así que la primera vez se copian de la app a la carpeta
// de datos. Ocupan unos 100 MB de memoria mientras se usan: si pasa un rato sin
// hablar, se sueltan.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import '../datos/registro_errores.dart';
import '../helpers/oido.dart';
import '../helpers/tono_voz.dart';
import 'oido.dart';

Oido crear() => OidoSherpa();

class OidoSherpa implements Oido {
  OidoSherpa({this.carpeta, this.biblioteca});

  /// Dónde están ya los modelos y el programa (pruebas); en la app, null.
  @visibleForTesting
  final String? carpeta, biblioteca;

  /// Si cambian los modelos, cambia el número: así se vuelven a copiar.
  /// Está también en las reglas de respaldo de Android (res/xml): con estos
  /// archivos se pasaría del límite y no se respaldaría tu progreso.
  static const _version = 'oido-1';
  static const archivos = [
    'sonidos_encoder.onnx',
    'sonidos_decoder.onnx',
    'sonidos_joiner.onnx',
    'sonidos_tokens.txt',
    'letras.onnx',
    'letras_tokens.txt',
  ];

  static const _descanso = Duration(minutes: 3);

  Future<SendPort>? _hilo;
  Timer? _reloj;

  /// No arrancó en este teléfono: no se vuelve a intentar hasta abrir la app.
  bool _falla = false;

  @override
  bool get sePuede => !_falla && (biblioteca != null || Platform.isAndroid || Platform.isIOS);

  @override
  Future<void> preparar() async => _listo();

  Future<SendPort?> _listo() async {
    if (!sePuede) return null;
    _reloj?.cancel();
    _reloj = Timer(_descanso, soltar);
    final hilo = _hilo ??= _arrancar();
    try {
      return await hilo;
    } catch (e, pila) {
      if (_hilo == hilo) _hilo = null;
      if (!_falla) unawaited(RegistroErrores.registrar('Reconocer la voz', e, pila));
      _falla = true;
      return null;
    }
  }

  Future<SendPort> _arrancar() async {
    final donde = carpeta ?? await _copiar();
    final respuesta = ReceivePort();
    try {
      await Isolate.spawn(_trabajar, (respuesta.sendPort, donde, biblioteca), errorsAreFatal: true);
      final r = await respuesta.first;
      if (r is SendPort) return r;
      throw StateError('$r');
    } finally {
      respuesta.close();
    }
  }

  /// De la app a la carpeta de datos, una sola vez.
  static Future<String> _copiar() async {
    final base = Directory(await getDatabasesPath());
    final dir = Directory(p.join(base.path, _version));
    await dir.create(recursive: true);
    for (final nombre in archivos) {
      final destino = File(p.join(dir.path, nombre));
      if (await destino.exists()) continue;
      final datos = await rootBundle.load('assets/oido/$nombre');
      // Con otro nombre hasta que esté completo, por si se cierra la app.
      final parcial = File('${destino.path}.tmp');
      await parcial.writeAsBytes(datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes), flush: true);
      await parcial.rename(destino.path);
    }
    // Los de una versión anterior ya no se usan.
    await for (final d in base.list()) {
      final nombre = p.basename(d.path);
      if (d is Directory && nombre.startsWith('oido-') && nombre != _version) await d.delete(recursive: true);
    }
    return dir.path;
  }

  @override
  Future<LoOido?> escuchar(VozGrabada voz) async {
    final hilo = await _listo();
    if (hilo == null) return null;
    final respuesta = ReceivePort();
    try {
      hilo.send((respuesta.sendPort, TransferableTypedData.fromList([_preparada(voz)]), voz.tasa));
      final r = await respuesta.first.timeout(const Duration(seconds: 30));
      if (r is (List<String>, String)) return LoOido.dePartes(r.$1, r.$2);
      unawaited(RegistroErrores.registrar('Reconocer la voz', '$r', StackTrace.current));
      return null;
    } on TimeoutException {
      soltar();
      return null;
    } finally {
      respuesta.close();
    }
  }

  /// De −1 a 1, y con un volumen parejo: hay micrófonos que graban muy bajito.
  static Float32List _preparada(VozGrabada voz) {
    var tope = 1;
    for (final m in voz.muestras) {
      tope = max(tope, m.abs());
    }
    final factor = min(0.7 / tope, 20 / 32768);
    final x = Float32List(voz.muestras.length);
    for (var i = 0; i < x.length; i++) {
      x[i] = voz.muestras[i] * factor;
    }
    return x;
  }

  /// Libera la memoria. La próxima vez se vuelven a abrir.
  void soltar() {
    _reloj?.cancel();
    final hilo = _hilo;
    _hilo = null;
    hilo?.then((h) => h.send(null), onError: (_) {});
  }
}

/// El otro hilo: abre los modelos y contesta cada grabación, hasta que le
/// mandan null.
void _trabajar((SendPort, String, String?) datos) {
  final (avisar, carpeta, biblioteca) = datos;
  final sherpa.OnlineRecognizer sonidos, letras;
  try {
    sherpa.initBindings(biblioteca);
    String de(String nombre) => p.join(carpeta, nombre);
    sherpa.OnlineRecognizer abrir(sherpa.OnlineModelConfig modelo) =>
        sherpa.OnlineRecognizer(sherpa.OnlineRecognizerConfig(model: modelo, enableEndpoint: false));
    sonidos = abrir(sherpa.OnlineModelConfig(
      transducer: sherpa.OnlineTransducerModelConfig(
        encoder: de('sonidos_encoder.onnx'),
        decoder: de('sonidos_decoder.onnx'),
        joiner: de('sonidos_joiner.onnx'),
      ),
      tokens: de('sonidos_tokens.txt'),
      numThreads: 1,
      debug: false,
    ));
    letras = abrir(sherpa.OnlineModelConfig(
      zipformer2Ctc: sherpa.OnlineZipformer2CtcModelConfig(model: de('letras.onnx')),
      tokens: de('letras_tokens.txt'),
      numThreads: 2,
      debug: false,
    ));
  } catch (e) {
    avisar.send('$e');
    return;
  }

  sherpa.OnlineRecognizerResult oir(sherpa.OnlineRecognizer modelo, Float32List x, int tasa) {
    final flujo = modelo.createStream();
    try {
      flujo.acceptWaveform(samples: x, sampleRate: tasa);
      // Un poco de silencio, para que no se pierda la última sílaba.
      flujo.acceptWaveform(samples: Float32List(tasa * 6 ~/ 10), sampleRate: tasa);
      flujo.inputFinished();
      while (modelo.isReady(flujo)) {
        modelo.decode(flujo);
      }
      return modelo.getResult(flujo);
    } finally {
      flujo.free();
    }
  }

  final puerto = ReceivePort();
  puerto.listen((pedido) {
    if (pedido is! (SendPort, TransferableTypedData, int)) {
      puerto.close();
      sonidos.free();
      letras.free();
      return;
    }
    final (contestar, bytes, tasa) = pedido;
    try {
      final x = bytes.materialize().asFloat32List();
      contestar.send((oir(sonidos, x, tasa).tokens, oir(letras, x, tasa).text));
    } catch (e) {
      contestar.send('$e');
    }
  });
  avisar.send(puerto.sendPort);
}
