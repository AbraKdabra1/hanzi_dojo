// ─────────────────────────────────────────────────────────────────────────────
// pantalla_modo.dart — Estudiar: con o sin silueta, y qué
//
// 1. Novato o experto (se recuerda; la primera vez, novato):
//    Novato  → ves la silueta del carácter y, si te equivocas, una animación
//              del trazo correcto.
//    Experto → sin silueta ni animación: escribes de memoria (la pista roja
//              del trazo correcto sí aparece al equivocarte).
// 2. Qué estudiar: niveles HSK oficiales o radicales Kangxi y sus familias.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/simbolo.dart';
import 'pantalla_radicales.dart';
import 'pantalla_seleccion.dart';

class PantallaModo extends StatefulWidget {
  const PantallaModo({super.key});

  @override
  State<PantallaModo> createState() => _PantallaModoState();
}

class _PantallaModoState extends State<PantallaModo> {
  bool _novato = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final novato = await DatosApp.de(context).modoNovato();
      if (mounted) setState(() => _novato = novato);
    });
  }

  void _elegir(bool novato) {
    setState(() => _novato = novato);
    DatosApp.de(context).guardarModoNovato(novato);
  }

  void _ir(Widget pantalla) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Estudiar')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: true, label: Text(tr('Novato'))),
                  ButtonSegment(value: false, label: Text(tr('Experto'))),
                ],
                selected: {_novato},
                onSelectionChanged: (elegido) => _elegir(elegido.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
              child: Text(
                _novato
                    ? tr('Ves la silueta del carácter y, si te equivocas, cómo va el trazo.')
                    : tr('Escribes de memoria, sin silueta.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.suave, height: 1.35),
              ),
            ),
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '级',
                titulo: tr('Niveles HSK'),
                detalle: tr('Los 3,000 caracteres, por nivel'),
                sigue: true,
                onTap: () => _ir(PantallaSeleccion(modoNovato: _novato)),
              ),
              FilaLista(
                hanzi: '部',
                titulo: tr('Radicales Kangxi'),
                detalle: tr('Los 214 y sus familias'),
                onTap: () => _ir(PantallaRadicales(modoNovato: _novato)),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
