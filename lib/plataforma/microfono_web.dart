// En la web (ver microfono.dart): graba el navegador y él mismo decodifica lo
// que grabó. Todo pasa en la página; no se manda a ningún servidor.

import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../helpers/tono_voz.dart';
import 'microfono.dart';

Microfono crear() => _MicrofonoWeb();

class _MicrofonoWeb implements Microfono {
  web.MediaStream? _flujo;
  web.MediaRecorder? _grabadora;
  web.AnalyserNode? _medidor;
  final List<web.Blob> _trozos = [];
  Timer? _limite;

  /// Uno para todo: los navegadores dejan crear pocos.
  web.AudioContext? _contexto;
  web.AudioBufferSourceNode? _suena;
  Completer<void>? _espera;

  web.AudioContext get _audio => _contexto ??= web.AudioContext();

  @override
  Future<InicioGrabacion> empezar() async {
    await callar();
    _soltar();
    // Se crea aquí, todavía dentro del toque: Safari no lo deja sonar si no.
    final audio = _audio;
    try {
      await audio.resume().toDart;
      _flujo = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(
            // La voz tal cual: si el navegador le sube el volumen o le «limpia»
            // el ruido, se come el final de un 4.º tono y parece un 1.º.
            audio: web.MediaTrackConstraints(
              echoCancellation: false.toJS,
              autoGainControl: false.toJS,
              noiseSuppression: false.toJS,
            ),
          ))
          .toDart;
    } catch (e) {
      _soltar();
      return '$e'.contains('NotAllowed') || '$e'.contains('Permission')
          ? InicioGrabacion.sinPermiso
          : InicioGrabacion.noDisponible;
    }
    try {
      final medidor = _medidor = audio.createAnalyser()..fftSize = 1024;
      audio.createMediaStreamSource(_flujo!).connect(medidor);
      _trozos.clear();
      final grabadora = _grabadora = web.MediaRecorder(_flujo!);
      grabadora.ondataavailable = ((web.BlobEvent e) {
        if (e.data.size > 0) _trozos.add(e.data);
      }).toJS;
      grabadora.start();
      _limite = Timer(Microfono.maximo, () {
        if (grabadora.state == 'recording') grabadora.pause();
      });
      return InicioGrabacion.grabando;
    } catch (_) {
      _soltar();
      return InicioGrabacion.noDisponible;
    }
  }

  @override
  Future<double> nivel() async {
    final medidor = _medidor;
    if (medidor == null) return 0;
    final x = Float32List(medidor.fftSize).toJS;
    medidor.getFloatTimeDomainData(x);
    return x.toDart.fold<double>(0, (a, v) => max(a, v.abs()));
  }

  @override
  Future<VozGrabada?> terminar() async {
    final grabadora = _grabadora;
    if (grabadora == null) return null;
    final fin = Completer<void>();
    grabadora.onstop = ((web.Event _) => fin.complete()).toJS;
    grabadora.stop();
    await fin.future;
    final tipo = grabadora.mimeType;
    final trozos = [..._trozos];
    _soltar();
    if (trozos.isEmpty) return null;
    try {
      final datos = await web.Blob(trozos.toJS, web.BlobPropertyBag(type: tipo)).arrayBuffer().toDart;
      final sonido = await _audio.decodeAudioData(datos).toDart;
      final x = sonido.getChannelData(0).toDart;
      final m = Int16List(x.length);
      for (var i = 0; i < x.length; i++) {
        m[i] = (x[i] * 32767).clamp(-32768, 32767).round();
      }
      return VozGrabada(m, sonido.sampleRate.round());
    } catch (_) {
      return null; // el navegador no pudo leer lo que él mismo grabó
    }
  }

  @override
  Future<void> cancelar() async => _soltar();

  /// Apaga el micrófono (se quita el aviso rojo del navegador).
  void _soltar() {
    _limite?.cancel();
    if (_grabadora case final g? when g.state != 'inactive') g.stop();
    _grabadora = null;
    _medidor = null;
    _trozos.clear();
    for (final pista in _flujo?.getTracks().toDart ?? const <web.MediaStreamTrack>[]) {
      pista.stop();
    }
    _flujo = null;
  }

  @override
  Future<void> tocar(VozGrabada voz) async {
    await callar();
    final m = voz.muestras;
    if (m.isEmpty) return;
    final x = Float32List(m.length);
    for (var i = 0; i < m.length; i++) {
      x[i] = m[i] / 32768;
    }
    final audio = _audio;
    final sonido = audio.createBuffer(1, m.length, voz.tasa)..copyToChannel(x.toJS, 0);
    final espera = _espera = Completer<void>();
    final suena = _suena = audio.createBufferSource()..buffer = sonido;
    suena.onended = ((web.Event _) {
      if (!espera.isCompleted) espera.complete();
    }).toJS;
    suena.connect(audio.destination);
    suena.start();
    await espera.future;
  }

  @override
  Future<void> callar() async {
    final espera = _espera, suena = _suena;
    _espera = null;
    _suena = null;
    if (espera == null || espera.isCompleted) return;
    espera.complete();
    suena?.stop();
  }

  @override
  Future<bool> abrirAjustes() async => false;
}
