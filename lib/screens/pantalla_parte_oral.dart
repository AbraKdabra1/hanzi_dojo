// ─────────────────────────────────────────────────────────────────────────────
// pantalla_parte_oral.dart — La parte oral del simulacro
//
// Cinco oraciones del nivel para leerlas en voz alta: las dices, oyes cómo
// suenan y decides si se parecen; si quieres, te grabas y te oyes. No cuenta
// para la calificación: la app no puede juzgar una frase entera, y en el examen
// oficial hablar es una prueba aparte.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/repositorio_camino.dart';
import '../idioma.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_dialogo.dart';
import '../widgets/velocidad_voz.dart';

class PantallaParteOral extends StatefulWidget {
  const PantallaParteOral({super.key, required this.nivel});

  final int nivel;

  static const cuantas = 5;

  @override
  State<PantallaParteOral> createState() => _PantallaParteOralState();
}

class _PantallaParteOralState extends State<PantallaParteOral> {
  List<OracionCamino>? _oraciones;
  bool _terminada = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final todas = await DatosApp.de(context).oracionesDelCamino(widget.nivel);
    // Sin las del diálogo, que ya se dijeron en su unidad.
    final sueltas = {
      for (final o in todas)
        if (o.quien.isEmpty && o.palabras.length >= 4 && o.palabras.length <= 10) o.chino: o,
    }.values.toList()
      ..shuffle(Random());
    if (!mounted) return;
    setState(() {
      _oraciones = sueltas.take(PantallaParteOral.cuantas).toList();
      _terminada = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final oraciones = _oraciones;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Parte oral'),
          subtitulo: 'HSK ${widget.nivel}',
          acciones: const [BotonVelocidad(), SizedBox(width: 8)],
        ),
        body: SafeArea(
          top: false,
          child: oraciones == null
              ? const Center(child: CircularProgressIndicator())
              : _terminada
                  ? MensajeCentrado(
                      simbolo: '好',
                      titulo: tr('{0}: listo', [tr('Parte oral')]),
                      acciones: [
                        OutlinedButton(onPressed: _cargar, child: Text(tr('Otras cinco'))),
                        FilledButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Terminar'))),
                      ],
                    )
                  : TarjetaDecir(
                      key: ObjectKey(oraciones),
                      dialogo: oraciones,
                      papel: null,
                      onDicha: (o) =>
                          DatosApp.de(context).anotarEnCamino('decir:${o.id}', correcto: true),
                      onSiguiente: () => setState(() => _terminada = true),
                    ),
        ),
      ),
    );
  }
}
