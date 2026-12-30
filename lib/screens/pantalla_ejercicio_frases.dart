// ─────────────────────────────────────────────────────────────────────────────
// pantalla_ejercicio_frases.dart — Ejercicios de las frases esenciales
//
// Rondas de hasta 10 frases de una situación (o de todas): primero las que
// tocan hoy, luego las que nunca has practicado (frases.dart, elegirRonda). El
// ejercicio en sí, «Escuchar y elegir» o «Armar la frase», es
// widgets/tarjeta_frase.dart.
// Cada respuesta va al repaso espaciado de la frase (registrarFrase): bien a la
// primera, Medio; si no, Difícil.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/frases.dart';
import '../datos/repositorio_frases.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_frase.dart';
import '../widgets/velocidad_voz.dart';
import '../idioma.dart';

class PantallaEjercicioFrases extends StatefulWidget {
  const PantallaEjercicioFrases({super.key, required this.modo, this.situacion});

  final ModoFrase modo;

  /// null = frases de todas las situaciones.
  final Situacion? situacion;

  @override
  State<PantallaEjercicioFrases> createState() => _PantallaEjercicioFrasesState();
}

class _PantallaEjercicioFrasesState extends State<PantallaEjercicioFrases> {
  final _azar = Random();
  bool _cargando = true;

  /// Todas las frases (de aquí salen los distractores) y las de esta ronda.
  List<Frase> _todas = const [];
  List<Frase> _ronda = const [];
  int _indice = 0;
  int _aciertos = 0;
  bool get _escuchando => widget.modo == ModoFrase.escuchar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _nuevaRonda());
  }

  @override
  void dispose() {
    Voz.detener();
    super.dispose();
  }

  Future<void> _nuevaRonda() async {
    setState(() {
      _cargando = true;
      _indice = 0;
      _aciertos = 0;
    });
    final todas = await DatosApp.de(context).frases();
    final candidatas = [
      for (final f in todas)
        if (widget.situacion == null || f.situacion == widget.situacion) f,
    ];
    if (!mounted) return;
    setState(() {
      _todas = todas;
      _ronda = elegirRonda(candidatas, _azar, ahora: DateTime.now());
      _cargando = false;
    });
  }

  /// Guarda la respuesta en el repaso de la frase y en ejercicios.
  void _contestada(bool bien, String respuesta, int duracionMs) {
    setState(() {
      if (bien) _aciertos++;
    });
    DatosApp.de(context)
        .registrarFrase(_ronda[_indice], calificacionFrase(bien: bien), respuesta: respuesta, duracionMs: duracionMs);
  }

  @override
  Widget build(BuildContext context) {
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: _escuchando ? tr('Escuchar y elegir') : tr('Armar la frase'),
          subtitulo: widget.situacion?.nombre ?? tr('Frases esenciales'),
          acciones: [
            const BotonVelocidad(),
            BotonReportar(
              donde: () => _indice < _ronda.length
                  ? tr('Frase esencial: {0} ({1})', [_ronda[_indice].chino, _ronda[_indice].pinyin])
                  : tr('Frases esenciales'),
            ),
          ],
        ),
        body: SafeArea(top: false, child: _cuerpo(context)),
      ),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_ronda.isEmpty) return MensajeCentrado(simbolo: '空', titulo: tr('No hay frases para practicar'));
    if (_indice >= _ronda.length) {
      return ResumenRonda(aciertos: _aciertos, total: _ronda.length, onOtraRonda: _nuevaRonda);
    }
    return Column(
      children: [
        EncabezadoRonda(indice: _indice, total: _ronda.length, aciertos: _aciertos),
        Expanded(
          child: TarjetaFrase(
            key: ValueKey(_indice),
            frase: _ronda[_indice],
            todas: _todas,
            modo: widget.modo,
            onContestada: _contestada,
            onSiguiente: () => setState(() => _indice++),
            textoSiguiente: _indice + 1 < _ronda.length ? null : tr('Ver resultado'),
          ),
        ),
      ],
    );
  }
}
