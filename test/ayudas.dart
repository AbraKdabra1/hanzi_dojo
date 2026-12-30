// Lo que usan varias pruebas.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/helpers/oido.dart';
import 'package:hanzi_dojo/helpers/tono_voz.dart';
import 'package:hanzi_dojo/plataforma/microfono.dart';
import 'package:hanzi_dojo/plataforma/oido.dart';

/// Deja terminadas las unidades del camino hasta [hasta] (todas, si no se
/// dice). Sin camino pendiente, «Continuar» da además cosas nuevas por nivel.
Future<void> terminarCamino(BaseDatos base, {int hasta = 999}) => base.db.execute('''
      INSERT INTO progreso_unidades (unidad, pasos, terminada, saltada, ultima_vez)
      SELECT id, 127, 1790000000 + id, 0, 1790000000 + id FROM c.unidades WHERE id <= $hasta
    ''');

/// Una voz de mentira que sigue [tono] (semitonos alrededor de [centro] Hz, con
/// t de 0 a 1), con sus armónicos, silencio en las orillas y [ruido].
VozGrabada voz(double Function(double t) tono, {double centro = 200, int ms = 450, int tasa = 16000, double ruido = 0.01}) {
  final azar = Random(3);
  final orilla = tasa ~/ 5, n = tasa * ms ~/ 1000;
  final m = Int16List(n + 2 * orilla);
  var fase = 0.0;
  for (var i = 0; i < m.length; i++) {
    var v = (azar.nextDouble() - 0.5) * 2 * ruido;
    final k = i - orilla;
    if (k >= 0 && k < n) {
      final t = k / n;
      fase += 2 * pi * centro * pow(2, tono(t) / 12) / tasa;
      final fuerza = 0.4 * min(1.0, min(t, 1 - t) * 12);
      v += fuerza * (sin(fase) + 0.6 * sin(2 * fase) + 0.4 * sin(3 * fase) + 0.2 * sin(4 * fase)) / 2.2;
    }
    m[i] = (v * 32767).clamp(-32768, 32767).round();
  }
  return VozGrabada(m, tasa);
}

/// Cómo se mueve la voz en cada tono, en semitonos.
double Function(double) tonoDe(int t) => switch (t) {
      1 => (_) => 3,
      2 => (x) => -2 + 7 * max(0, x - 0.25) / 0.75,
      3 => (x) => x < 0.55 ? 1 - 9 * x : -4 + 12 * (x - 0.55),
      _ => (x) => x < 0.2 ? 4 : 4 - 11 * (x - 0.2),
    };

/// Un oído que siempre entiende [loOido].
class OidoDeMentira implements Oido {
  OidoDeMentira(this.loOido);

  LoOido? loOido;
  bool hay = true;
  int preparado = 0, escuchadas = 0;

  /// Si no es null, contesta hasta que se complete.
  Completer<void>? espera;

  @override
  bool get sePuede => hay;

  @override
  Future<void> preparar() async => preparado++;

  @override
  Future<LoOido?> escuchar(VozGrabada voz) async {
    escuchadas++;
    final respuesta = loOido;
    await espera?.future;
    return respuesta;
  }
}

/// Un micrófono que «oye» lo que diga [siguiente].
class MicrofonoDeMentira implements Microfono {
  MicrofonoDeMentira(this.siguiente);

  VozGrabada? Function() siguiente;
  InicioGrabacion inicio = InicioGrabacion.grabando;
  int abierto = 0, tocadas = 0, _preguntas = 0;

  /// Si sigues hablando. null: medio segundo y te callas.
  bool? hablando;

  /// Cuánto dura lo que se toca (nada, si no se dice).
  Duration dura = Duration.zero;

  /// Lo que se está oyendo ahora.
  VozGrabada? sonando;
  Completer<void>? _fin;

  @override
  Future<InicioGrabacion> empezar() async {
    if (inicio == InicioGrabacion.grabando) abierto++;
    _preguntas = 0;
    return inicio;
  }

  @override
  Future<double> nivel() async => hablando ?? _preguntas++ < 6 ? 0.4 : 0.005;

  @override
  Future<VozGrabada?> terminar() async {
    abierto--;
    return siguiente();
  }

  @override
  Future<void> cancelar() async => abierto--;

  @override
  Future<void> tocar(VozGrabada voz) async {
    await callar();
    tocadas++;
    if (dura == Duration.zero) return;
    sonando = voz;
    final fin = _fin = Completer<void>();
    final reloj = Timer(dura, callar);
    await fin.future;
    reloj.cancel();
  }

  @override
  Future<void> callar() async {
    sonando = null;
    final fin = _fin;
    _fin = null;
    fin?.complete();
  }

  @override
  Future<bool> abrirAjustes() async => true;
}
