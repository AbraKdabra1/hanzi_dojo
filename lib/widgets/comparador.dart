// ─────────────────────────────────────────────────────────────────────────────
// comparador.dart — Oír la voz nativa y la tuya, una junto a la otra
//
//   Comparador     → la grabación de lo que estás practicando y lo que suena:
//                    la nativa, la tuya o las dos seguidas. Solo una cosa a la
//                    vez: al grabar se calla lo que suena, y al oír se deja de
//                    grabar. Al pasar a otra cosa ([nueva]) nada de lo anterior
//                    vuelve a sonar.
//   PanelComparar  → los botones: Nativa, La tuya y las dos seguidas. Mientras
//                    una suena su botón se pinta, y al tocarlo se calla.
//   BotonLasDos    → solo el de las dos seguidas.
//
// Si se dice qué toca decir ([frase]), la app además escucha tu grabación
// (plataforma/oido.dart) y deja en [revision] qué se entendió; lo muestra
// panel_oido.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';

import '../helpers/oido.dart';
import '../helpers/tono_voz.dart';
import '../idioma.dart';
import '../plataforma/microfono.dart';
import '../plataforma/oido.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'grabador.dart';

enum QueSuena { nativa, tuya }

class Comparador extends ChangeNotifier {
  Comparador({
    required this.nativa,
    required this.alGrabar,
    this.frase,
    Duration pausa = const Duration(milliseconds: 700),
  }) {
    grabador = Grabador(antes: _antesDeGrabar, pausa: pausa, onVoz: _llego);
  }

  /// Dice lo que se practica ahora y vuelve cuando acaba de sonar.
  final Future<void> Function({bool lento}) nativa;

  /// Terminaste de grabarte ([voz] ya es la nueva).
  final VoidCallback alGrabar;

  /// Lo que toca decir y su pinyin (una sílaba por carácter), para revisarlo.
  final (String, List<String>) Function()? frase;

  late final Grabador grabador;

  /// Lo que grabaste, tal cual, y listo para oírse.
  VozGrabada? voz;
  VozGrabada? _paraOir;

  /// Qué se entendió de [voz]; null si aún no se sabe o no se pudo.
  Revision? revision;

  /// La app está escuchando tu grabación.
  bool revisando = false;

  QueSuena? suena;

  /// Cada vez que se pide oír, callar o grabar, lo de antes deja de seguir.
  int _turno = 0;
  bool _cerrado = false;

  void _llego(VozGrabada nueva) {
    voz = nueva;
    _paraOir = paraOir(nueva);
    unawaited(_revisar(nueva));
    notifyListeners();
    alGrabar();
  }

  Future<void> _antesDeGrabar() {
    // Mientras hablas se abren los modelos: así la respuesta llega enseguida.
    if (frase != null && Oido.disponible) unawaited(Oido.actual.preparar());
    return callar();
  }

  /// Escucha [nueva] y la compara con lo que tocaba decir.
  Future<void> _revisar(VozGrabada nueva) async {
    revision = null;
    revisando = frase != null && Oido.disponible;
    if (!revisando) return;
    final (chino, silabas) = frase!();
    final oido = await Oido.actual.escuchar(nueva);
    final lecturas = await Voz.lecturas();
    if (_cerrado || !identical(voz, nueva)) return; // ya va otra
    revisando = false;
    revision = oido == null ? null : Revision.de(chino, silabas, oido, lecturas);
    notifyListeners();
  }

  /// Suenan en ese orden, una tras otra.
  Future<void> oir(List<QueSuena> cuales, {bool lento = false}) async {
    final turno = ++_turno;
    unawaited(grabador.descartar());
    try {
      for (final cual in cuales) {
        final mia = _paraOir;
        if (cual == QueSuena.tuya && mia == null) continue;
        suena = cual;
        notifyListeners();
        if (cual == QueSuena.tuya) {
          await Voz.detener();
          if (turno != _turno) return;
          await Microfono.actual.tocar(mia!);
        } else {
          await Microfono.actual.callar();
          if (turno != _turno) return;
          await nativa(lento: lento);
        }
        if (turno != _turno) return;
      }
    } finally {
      if (turno == _turno && suena != null) {
        suena = null;
        notifyListeners();
      }
    }
  }

  Future<void> callar() async {
    _turno++;
    if (suena != null) {
      suena = null;
      if (!_cerrado) notifyListeners();
    }
    // A la vez: si una esperara a la otra, callaría lo que se pida enseguida.
    await Future.wait([Microfono.actual.callar(), Voz.detener()]);
  }

  /// Otra palabra, otra línea u otro intento: se olvida lo grabado, y lo que
  /// se estuviera grabando.
  Future<void> nueva() async {
    voz = _paraOir = null;
    revision = null;
    revisando = false;
    unawaited(grabador.descartar());
    await callar();
  }

  @override
  void dispose() {
    _cerrado = true;
    grabador.dispose();
    unawaited(callar());
    super.dispose();
  }
}

class PanelComparar extends StatelessWidget {
  const PanelComparar({super.key, required this.comparador, this.modelo});

  final Comparador comparador;

  /// Cómo se llama lo que se imita, si no es una grabación nativa.
  final String? modelo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([comparador, comparador.grabador]),
      builder: (context, _) {
        final grabando = comparador.grabador.grabando;
        final conMia = comparador.voz != null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: _oir(context, QueSuena.nativa, modelo ?? tr('Nativa'))),
                const SizedBox(width: 10),
                Expanded(
                  child: conMia && !grabando
                      ? _oir(context, QueSuena.tuya, tr('La tuya'))
                      : _boton(
                          context,
                          icono: grabando ? Icons.stop_rounded : Icons.mic_rounded,
                          texto: grabando ? tr('Te escucho…') : tr('Grabar la mía'),
                          marcado: grabando,
                          onTap: comparador.grabador.tocar,
                        ),
                ),
              ],
            ),
            if (conMia && !grabando)
              BotonLasDos(comparador: comparador),
          ],
        );
      },
    );
  }

  Widget _oir(BuildContext context, QueSuena cual, String texto) {
    final suena = comparador.suena == cual;
    return _boton(
      context,
      icono: suena ? Icons.stop_rounded : Icons.volume_up_outlined,
      texto: texto,
      marcado: suena,
      onTap: suena ? comparador.callar : () => comparador.oir([cual]),
      // Como en toda la app: mantener presionado, despacio.
      onLento: cual == QueSuena.nativa ? () => comparador.oir([cual], lento: true) : null,
    );
  }

  Widget _boton(
    BuildContext context, {
    required IconData icono,
    required String texto,
    required bool marcado,
    required VoidCallback onTap,
    VoidCallback? onLento,
  }) {
    final c = context.colores;
    return OutlinedButton.icon(
      onPressed: onTap,
      onLongPress: onLento,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        foregroundColor: c.tinta,
        backgroundColor: marcado ? Color.alphaBlend(c.sonando, c.tarjeta) : c.tarjeta,
        side: BorderSide(color: marcado ? c.acento : c.bordeLienzo),
      ),
      icon: Icon(icono, size: 20, color: marcado ? c.acento : c.tinta),
      label: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// La nativa y enseguida la tuya.
class BotonLasDos extends StatelessWidget {
  const BotonLasDos({super.key, required this.comparador});

  final Comparador comparador;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => comparador.oir(const [QueSuena.nativa, QueSuena.tuya]),
        icon: const Icon(Icons.repeat_rounded, size: 20),
        label: Text(tr('Oír las dos voces')),
        style: TextButton.styleFrom(foregroundColor: context.colores.tinta),
      );
}
