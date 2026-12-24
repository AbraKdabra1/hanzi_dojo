// ─────────────────────────────────────────────────────────────────────────────
// pantalla_parrafo.dart — El párrafo del simulacro (desde HSK 4)
//
// Uno de los temas del nivel, al azar, para escribirlo y compararlo con el
// texto de su unidad. No cuenta para la calificación: la app no puede juzgar un
// texto libre, y en el examen oficial lo califica una persona o su sistema.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/repositorio_camino.dart';
import '../idioma.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_parrafo.dart';

class PantallaParrafo extends StatefulWidget {
  const PantallaParrafo({super.key, required this.nivel});

  final int nivel;

  @override
  State<PantallaParrafo> createState() => _PantallaParrafoState();
}

class _PantallaParrafoState extends State<PantallaParrafo> {
  LecturaCamino? _lectura;
  bool _terminado = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final todas = await DatosApp.de(context).lecturasDelCamino(widget.nivel);
    final otras = [for (final l in todas) if (l.parrafo != null && l.unidad != _lectura?.unidad) l];
    if (!mounted || otras.isEmpty) return;
    setState(() {
      _lectura = otras[Random().nextInt(otras.length)];
      _terminado = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = _lectura;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Un párrafo'), subtitulo: 'HSK ${widget.nivel}'),
        body: SafeArea(
          top: false,
          child: l == null
              ? const Center(child: CircularProgressIndicator())
              : _terminado
                  ? MensajeCentrado(
                      simbolo: '好',
                      titulo: tr('{0}: listo', [tr('Un párrafo')]),
                      acciones: [
                        OutlinedButton(onPressed: _cargar, child: Text(tr('Otro tema'))),
                        FilledButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Terminar'))),
                      ],
                    )
                  : TarjetaParrafo(
                      key: ValueKey(l.unidad),
                      parrafo: l.parrafo!,
                      modelo: l,
                      // En el simulacro se empieza de cero y no se toca el de la unidad.
                      onGuardar: (_) {},
                      onSiguiente: () {
                        DatosApp.de(context).anotarEnCamino('parrafo:${l.unidad}', correcto: true);
                        setState(() => _terminado = true);
                      },
                    ),
        ),
      ),
    );
  }
}
