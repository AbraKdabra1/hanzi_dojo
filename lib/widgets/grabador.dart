// ─────────────────────────────────────────────────────────────────────────────
// grabador.dart — Grabar tu voz con un botón
//
//   Grabador       → abre el micrófono, escucha y se detiene solo cuando te
//                    callas (o al tocar otra vez). Avisa si no hay permiso o si
//                    no se oyó nada. Lo que se descarta ya no llega.
//   BotonGrabar    → el botón redondo: «Toca y dilo»; mientras graba, un aro
//                    crece con tu voz.
//   AvisoMicrofono → qué hacer si no hay permiso o no se pudo grabar.
//
// La voz está solo en la memoria (plataforma/microfono.dart).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../helpers/tono_voz.dart';
import '../idioma.dart';
import '../plataforma/microfono.dart';
import '../tema.dart';

class Grabador extends ChangeNotifier {
  Grabador({required this.onVoz, required this.antes, this.pausa = const Duration(milliseconds: 700)});

  final ValueChanged<VozGrabada> onVoz;

  /// Calla lo que esté sonando, para que no se grabe.
  final Future<void> Function() antes;

  /// Cuánto silencio después de hablar para darla por terminada.
  final Duration pausa;

  /// Si en este tiempo no se oye nada, se detiene.
  static const _espera = Duration(seconds: 5);
  static const _cada = Duration(milliseconds: 80);

  bool _abriendo = false;
  bool grabando = false;

  /// Qué tan fuerte se oye, de 0 a 1.
  double nivel = 0;

  /// Por qué no se pudo grabar la última vez.
  InicioGrabacion? falla;

  /// En la última grabación no se oyó nada.
  bool sinVoz = false;

  Timer? _reloj;
  bool _cerrado = false;

  /// Cambia al descartar: lo que venga de una grabación anterior ya no cuenta.
  int _turno = 0;

  Future<void> tocar() async {
    if (_abriendo) return;
    if (grabando) return terminar();
    _abriendo = true;
    final turno = _turno;
    final InicioGrabacion inicio;
    try {
      await antes();
      inicio = await Microfono.actual.empezar();
    } finally {
      _abriendo = false;
    }
    if (_cerrado || turno != _turno) {
      if (inicio == InicioGrabacion.grabando) await Microfono.actual.cancelar();
      return;
    }
    grabando = inicio == InicioGrabacion.grabando;
    falla = grabando ? null : inicio;
    sinVoz = false;
    nivel = 0;
    notifyListeners();
    if (grabando) _escuchar();
  }

  void _escuchar() {
    final t = Stopwatch()..start();
    var fuerte = 0.0;
    var ultimaVoz = Duration.zero;
    var preguntando = false;
    _reloj = Timer.periodic(_cada, (_) async {
      if (preguntando) return;
      preguntando = true;
      final n = await Microfono.actual.nivel();
      preguntando = false;
      if (!grabando || _cerrado) return;
      final va = t.elapsed;
      fuerte = max(fuerte, n);
      // Voz: bastante por encima del cuarto y no mucho más baja que lo más
      // fuerte que dijiste.
      if (n > 0.03 && n > fuerte * 0.18) ultimaVoz = va;
      nivel = n;
      notifyListeners();
      final hablo = ultimaVoz > Duration.zero;
      if (va >= Microfono.maximo || (hablo ? va - ultimaVoz >= pausa : va >= _espera)) unawaited(terminar());
    });
  }

  /// Se acabó: lo grabado llega a [onVoz], si se oyó algo.
  Future<void> terminar() async {
    if (!grabando) return;
    _reloj?.cancel();
    grabando = false;
    final turno = _turno;
    final voz = await Microfono.actual.terminar();
    if (_cerrado || turno != _turno) return;
    if (voz == null) falla = InicioGrabacion.noDisponible;
    sinVoz = voz != null && !seOyeAlgo(voz);
    notifyListeners();
    if (voz != null && !sinVoz) onVoz(voz);
  }

  /// Deja de grabar y tira lo grabado, aunque ya venga en camino.
  Future<void> descartar() async {
    _turno++;
    final grababa = grabando;
    if (!grababa && falla == null && !sinVoz) return;
    _reloj?.cancel();
    grabando = false;
    falla = null;
    sinVoz = false;
    if (!_cerrado) notifyListeners();
    if (grababa) await Microfono.actual.cancelar();
  }

  @override
  void dispose() {
    _cerrado = true;
    _reloj?.cancel();
    if (grabando) unawaited(Microfono.actual.cancelar());
    unawaited(Microfono.actual.callar());
    super.dispose();
  }
}

/// Botón redondo para grabar. Va junto a un [Grabador] que vive en la pantalla.
class BotonGrabar extends StatelessWidget {
  const BotonGrabar({super.key, required this.grabador, this.texto, this.tamano = 76});

  final Grabador grabador;

  /// Debajo del botón, cuando no graba («Toca y dilo»).
  final String? texto;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ListenableBuilder(
      listenable: grabador,
      builder: (context, _) {
        final grabando = grabador.grabando;
        final aro = grabando ? 6 + 16 * sqrt(grabador.nivel.clamp(0.0, 1.0)) : 0.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: tamano + 44,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  padding: EdgeInsets.all(aro),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.sonando),
                  child: Semantics(
                    button: true,
                    label: grabando ? tr('Terminar de grabar') : tr('Grabar tu voz'),
                    child: Material(
                      color: grabando ? c.acento : c.boton,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: grabador.tocar,
                        child: SizedBox.square(
                          dimension: tamano,
                          child: Icon(grabando ? Icons.stop_rounded : Icons.mic_rounded,
                              size: tamano * 0.44, color: grabando ? c.textoAcento : c.textoBoton),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (texto != null)
              Text(grabando ? tr('Te escucho…') : texto!, style: TextStyle(fontSize: 14, color: c.suave)),
          ],
        );
      },
    );
  }
}

/// Qué pasó con el micrófono, si algo falló. Si no, nada.
class AvisoMicrofono extends StatelessWidget {
  const AvisoMicrofono({super.key, required this.grabador});

  final Grabador grabador;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ListenableBuilder(
      listenable: grabador,
      builder: (context, _) {
        final falla = grabador.falla;
        if (falla == null && !grabador.sinVoz) return const SizedBox.shrink();
        final sinPermiso = falla == InicioGrabacion.sinPermiso;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            children: [
              Text(
                sinPermiso
                    ? tr('Para grabarte hace falta el permiso del micrófono. Tu voz no sale del teléfono: se compara aquí y se borra.')
                    : falla == null
                        ? tr('No te oí. Acerca el teléfono y dilo con más fuerza.')
                        : tr('No se pudo usar el micrófono. Puede que otra app lo esté usando.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: c.suave, height: 1.35),
              ),
              if (sinPermiso)
                TextButton(onPressed: Microfono.actual.abrirAjustes, child: Text(tr('Abrir los ajustes del teléfono'))),
            ],
          ),
        );
      },
    );
  }
}
