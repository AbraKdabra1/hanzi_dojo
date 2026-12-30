// ─────────────────────────────────────────────────────────────────────────────
// panel_oido.dart — Qué se entendió de lo que dijiste
//
// Debajo de tu grabación: «Se entendió todo», o las sílabas que sonaron a otra
// cosa, con lo que tocaba y lo que se oyó. Al tocar una, suena como debe ser. Es
// una observación, no una calificación: no cuenta para nada ni se guarda.
//
// Con [soloSonido] solo aparece si algo sonó a otra sílaba: en «Tu tono», de los
// tonos habla la curva.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../helpers/oido.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'comparador.dart';

class PanelOido extends StatelessWidget {
  const PanelOido({super.key, required this.comparador, this.soloSonido = false});

  final Comparador comparador;
  final bool soloSonido;

  /// Cuántas sílabas se enseñan: con más, ya no se sabe por dónde empezar.
  static const _maximo = 4;

  static List<SilabaOida> _marcas(Revision r, bool soloSonido) => [
        for (final s in r.porMejorar)
          if (!soloSonido || s.juicio != JuicioOido.tono) s,
      ];

  /// ¿Hay algo que decir de [r] con [soloSonido]?
  static bool avisa(Revision? r) => r != null && _marcas(r, true).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: comparador,
      builder: (context, _) {
        final c = context.colores;
        if (comparador.revisando) {
          return soloSonido ? const SizedBox.shrink() : _texto(tr('Escuchando lo que dijiste…'), color: c.suave);
        }
        final r = comparador.revision;
        if (r == null || (soloSonido && !avisa(r))) return const SizedBox.shrink();
        if (r.casiNada) {
          return _texto(tr('Casi no te entendí. Dilo más cerca del teléfono, o más despacio.'), color: c.tinta);
        }
        final marcas = _marcas(r, soloSonido);
        if (marcas.isEmpty) return _texto(tr('Se entendió todo'), color: c.bien, icono: Icons.check_rounded);
        final sobran = marcas.length - _maximo;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _texto(
                r.completa
                    ? tr('Se entendió. Cuida esto:')
                    : r.silabas.length == 1
                        ? tr('El sonido fue otro:')
                        : tr('Se entendieron {0} de {1} sílabas', [r.entendidas, r.silabas.length]),
                color: c.tinta,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [for (final s in marcas.take(_maximo)) _Silaba(comparador: comparador, oida: s)],
              ),
              if (sobran > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(tr('y {0} más', [sobran]), style: TextStyle(fontSize: 13, color: c.suave)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _texto(String texto, {required Color color, IconData? icono}) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icono != null) ...[Icon(icono, size: 18, color: color), const SizedBox(width: 6)],
            Flexible(
              child: Text(texto,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: color)),
            ),
          ],
        ),
      );
}

/// Lo que tocaba y cómo sonó. Al tocarla, suena bien dicha.
class _Silaba extends StatelessWidget {
  const _Silaba({required this.comparador, required this.oida});

  final Comparador comparador;
  final SilabaOida oida;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final (chino, silabas) = comparador.frase!();
    final caracter = String.fromCharCode(chino.runes.elementAt(oida.posicion));
    final pinyin = silabas[oida.posicion];
    final forma = RoundedRectangleBorder(
      side: BorderSide(color: oida.entendida ? c.bordeLienzo : c.mal),
      borderRadius: BorderRadius.circular(12),
    );
    return Semantics(
      button: true,
      child: Material(
        color: c.tarjeta,
        shape: forma,
        child: InkWell(
          customBorder: forma,
          onTap: () async {
            await comparador.callar();
            await Voz.decir(caracter, pinyin: [pinyin]);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$caracter $pinyin', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                Text(
                  oida.sono == null ? tr('no se oyó') : tr('sonó {0}', [oida.sono!]),
                  style: TextStyle(fontSize: 13, color: oida.entendida ? c.suave : c.mal),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
