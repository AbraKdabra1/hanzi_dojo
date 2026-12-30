// ─────────────────────────────────────────────────────────────────────────────
// pantalla_decir_frases.dart — «Decirla en voz alta» (Frases esenciales)
//
// Unas cuantas frases de una situación (o de todas), una por una: la dices, te
// grabas si quieres, y te comparas con el modelo; la app te dice qué se entendió.
// Es la misma tarjeta de los diálogos del camino (widgets/tarjeta_dialogo.dart).
// No cuenta para el repaso de la frase: eso lo hacen los otros dos ejercicios.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/frases.dart';
import '../datos/repositorio_frases.dart';
import '../idioma.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_dialogo.dart';
import '../widgets/velocidad_voz.dart';

class PantallaDecirFrases extends StatefulWidget {
  const PantallaDecirFrases({super.key, this.situacion});

  /// null = frases de todas las situaciones.
  final Situacion? situacion;

  @override
  State<PantallaDecirFrases> createState() => _PantallaDecirFrasesState();
}

class _PantallaDecirFrasesState extends State<PantallaDecirFrases> {
  static const _porRonda = 6;

  List<OracionCamino>? _frases;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final todas = await DatosApp.de(context).frases();
    final candidatas = [
      for (final f in todas)
        if (widget.situacion == null || f.situacion == widget.situacion) f,
    ];
    if (!mounted) return;
    setState(() => _frases = [
          for (final f in elegirRonda(candidatas, Random(), ahora: DateTime.now()).take(_porRonda))
            OracionCamino(
              id: f.id,
              chino: f.chino,
              pinyin: f.pinyin,
              silabas: f.silabas,
              palabras: f.palabras,
              espanol: f.espanol,
              ingles: f.ingles,
            ),
        ]);
  }

  @override
  Widget build(BuildContext context) {
    final frases = _frases;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Decirla en voz alta'),
          subtitulo: widget.situacion?.nombre ?? tr('Frases esenciales'),
          acciones: const [BotonVelocidad(), SizedBox(width: 8)],
        ),
        body: SafeArea(
          top: false,
          child: frases == null
              ? const Center(child: CircularProgressIndicator())
              : TarjetaDecir(
                  dialogo: frases,
                  papel: null,
                  onDicha: (_) {},
                  onSiguiente: () => Navigator.pop(context),
                ),
        ),
      ),
    );
  }
}
