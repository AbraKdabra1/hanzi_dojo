// En Android y iPhone (ver microfono.dart).

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../helpers/tono_voz.dart';
import 'microfono.dart';

Microfono crear() => _MicrofonoCanal();

class _MicrofonoCanal implements Microfono {
  static const _canal = MethodChannel('hanzi_dojo/microfono');

  /// Cada [tocar] nuevo interrumpe al anterior.
  int _turno = 0;
  Completer<void>? _espera;

  @override
  Future<InicioGrabacion> empezar() async {
    await callar();
    try {
      return switch (await _canal.invokeMethod<String>('empezar', {'maximoMs': Microfono.maximo.inMilliseconds})) {
        'grabando' => InicioGrabacion.grabando,
        'sinPermiso' => InicioGrabacion.sinPermiso,
        _ => InicioGrabacion.noDisponible,
      };
    } on PlatformException {
      return InicioGrabacion.noDisponible;
    } on MissingPluginException {
      return InicioGrabacion.noDisponible;
    }
  }

  @override
  Future<double> nivel() async => (await _canal.invokeMethod<double>('nivel')) ?? 0;

  @override
  Future<VozGrabada?> terminar() async {
    final r = await _canal.invokeMapMethod<String, Object?>('terminar');
    final pcm = r?['pcm'] as Uint8List?, tasa = r?['tasa'] as int?;
    if (pcm == null || tasa == null || pcm.length < 2) return null;
    // Se copia para que quede alineado de a dos bytes.
    return VozGrabada(Int16List.view(Uint8List.fromList(pcm).buffer, 0, pcm.length ~/ 2), tasa);
  }

  @override
  Future<void> cancelar() => _canal.invokeMethod<void>('cancelar');

  @override
  Future<void> tocar(VozGrabada voz) async {
    final turno = ++_turno;
    await _callar();
    if (turno != _turno) return;
    // Desde antes de pedirlo: así [callar] también alcanza a la que apenas va
    // a empezar.
    final espera = _espera = Completer<void>();
    final m = voz.muestras;
    await _canal.invokeMethod<void>('tocar', {
      'pcm': m.buffer.asUint8List(m.offsetInBytes, m.lengthInBytes),
      'tasa': voz.tasa,
    });
    final reloj = Timer(voz.duracion + const Duration(milliseconds: 200), () {
      if (!espera.isCompleted) espera.complete();
    });
    await espera.future;
    reloj.cancel();
  }

  @override
  Future<void> callar() {
    _turno++;
    return _callar();
  }

  Future<void> _callar() async {
    final espera = _espera;
    _espera = null;
    if (espera == null || espera.isCompleted) return; // no sonaba nada
    espera.complete();
    await _canal.invokeMethod<void>('callar');
  }

  @override
  Future<bool> abrirAjustes() async => await _canal.invokeMethod<bool>('abrirAjustes') ?? false;
}
