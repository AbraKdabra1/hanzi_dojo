// ─────────────────────────────────────────────────────────────────────────────
// pantalla_teclado.dart — Escribir oraciones con el teclado
//
// Rondas de diez oraciones de las unidades que ya empezaste: suena una y la
// escribes en chino con el teclado del teléfono (o con fichas, si no lo
// tienes). Se abre desde Repasar.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/repositorio_camino.dart';
import '../idioma.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_frase.dart';
import '../widgets/tarjeta_teclado.dart';
import '../widgets/velocidad_voz.dart';

class PantallaTeclado extends StatefulWidget {
  const PantallaTeclado({super.key});

  static const porRonda = 10;

  @override
  State<PantallaTeclado> createState() => _PantallaTecladoState();
}

class _PantallaTecladoState extends State<PantallaTeclado> {
  List<OracionCamino>? _ronda;
  int _indice = 0;
  int _aciertos = 0;
  bool _conFichas = false;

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
    setState(() => _ronda = null);
    final ronda = await DatosApp.de(context).oracionesParaTeclear(PantallaTeclado.porRonda);
    if (!mounted) return;
    setState(() {
      _ronda = ronda;
      _indice = 0;
      _aciertos = 0;
    });
  }

  void _contestada(bool bien, String _, int ms) {
    setState(() {
      if (bien) _aciertos++;
    });
    DatosApp.de(context).anotarEnCamino('oracion:${_ronda![_indice].id}', correcto: bien, duracionMs: ms);
  }

  @override
  Widget build(BuildContext context) {
    final ronda = _ronda;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Escribir con teclado'),
          acciones: [
            const BotonVelocidad(),
            BotonReportar(
              donde: () => ronda != null && _indice < ronda.length
                  ? '${tr('Escribir con teclado')}: ${ronda[_indice].chino}'
                  : tr('Escribir con teclado'),
            ),
          ],
        ),
        body: SafeArea(top: false, child: _cuerpo(ronda)),
      ),
    );
  }

  Widget _cuerpo(List<OracionCamino>? ronda) {
    if (ronda == null) return const Center(child: CircularProgressIndicator());
    if (_indice >= ronda.length) {
      return ResumenRonda(aciertos: _aciertos, total: ronda.length, onOtraRonda: _nuevaRonda);
    }
    final o = ronda[_indice];
    void seguir() => setState(() => _indice++);
    final textoSiguiente = _indice + 1 < ronda.length ? null : tr('Ver resultado');
    return Column(
      children: [
        EncabezadoRonda(indice: _indice, total: ronda.length, aciertos: _aciertos),
        Expanded(
          child: _conFichas
              ? TarjetaFrase(
                  key: ValueKey(('fichas', _indice)),
                  frase: o,
                  todas: ronda,
                  modo: ModoFrase.armar,
                  onContestada: _contestada,
                  onSiguiente: seguir,
                  textoSiguiente: textoSiguiente,
                )
              : TarjetaTeclado(
                  key: ValueKey(_indice),
                  frase: o,
                  onContestada: _contestada,
                  onSiguiente: seguir,
                  onConFichas: () => setState(() => _conFichas = true),
                  textoSiguiente: textoSiguiente,
                ),
        ),
      ],
    );
  }
}
