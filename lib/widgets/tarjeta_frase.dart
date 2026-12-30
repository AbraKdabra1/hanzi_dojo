// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_frase.dart — Una tarjeta con una frase esencial
//
//   · Conocer           → la frase, su pinyin, qué significa y cuándo se usa;
//                         suena sola. Nada que contestar.
//   · Escuchar y elegir → suena la frase y eliges qué significa entre cuatro
//                         (los distractores son de la misma situación).
//   · Armar la frase    → ves qué quiere decir y tocas las fichas en orden;
//                         sobran dos. Al comprobar suena la frase.
//
// La usan pantalla_ejercicio_frases.dart (rondas de una situación),
// pantalla_sesion.dart y los pasos del camino (pantalla_paso.dart, con las
// oraciones de la unidad). Cada tarjeta lleva su propia Key.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/frases.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'ejercicio.dart';

enum ModoFrase { conocer, escuchar, armar }

class TarjetaFrase extends StatefulWidget {
  const TarjetaFrase({
    super.key,
    required this.frase,
    required this.todas,
    required this.modo,
    required this.onSiguiente,
    this.onContestada,
    this.textoSiguiente,
  });

  final Oracion frase;

  /// De aquí salen los distractores y las fichas de más.
  final List<Oracion> todas;
  final ModoFrase modo;

  /// Contestaste (al conocerla no se llama).
  final void Function(bool bien, String respuesta, int duracionMs)? onContestada;

  /// Tocaste el botón para pasar a lo que sigue.
  final VoidCallback onSiguiente;

  /// Texto de ese botón (null: «Siguiente»).
  final String? textoSiguiente;

  @override
  State<TarjetaFrase> createState() => _TarjetaFraseState();
}

class _TarjetaFraseState extends State<TarjetaFrase> {
  bool _sonando = false;
  final Stopwatch _cronometro = Stopwatch()..start();

  /// null mientras no contestas; después, si estuvo bien.
  bool? _resultado;

  // Escuchar y elegir: la pregunta y la opción que tocaste.
  PreguntaFrase? _pregunta;
  int? _elegida;

  // Armar la frase: las fichas y las que vas poniendo, en orden.
  ArmarFrase? _armar;
  final List<int> _puestas = [];

  @override
  void initState() {
    super.initState();
    final azar = Random();
    if (widget.modo == ModoFrase.escuchar) _pregunta = PreguntaFrase.armar(widget.frase, widget.todas, azar);
    if (widget.modo == ModoFrase.armar) {
      _armar = ArmarFrase.armar(widget.frase, widget.todas, azar);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _escuchar();
      });
    }
  }

  Future<void> _escuchar({bool lento = false}) async {
    final f = widget.frase;
    setState(() => _sonando = true);
    await Voz.decir(f.chino, pinyin: f.silabas, rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  void _registrar({required bool bien, required String respuesta}) {
    setState(() => _resultado = bien);
    widget.onContestada?.call(bien, respuesta, _cronometro.elapsedMilliseconds);
  }

  void _contestar(int i) {
    if (_resultado != null) return;
    final pregunta = _pregunta!;
    _elegida = i;
    _registrar(bien: i == pregunta.correcta, respuesta: '${pregunta.opciones[i].id}');
  }

  void _tocarFicha(int i) {
    if (_resultado != null) return;
    setState(() {
      if (!_puestas.remove(i)) _puestas.add(i);
    });
  }

  void _comprobar() {
    final armar = _armar!;
    final elegidas = [for (final i in _puestas) armar.fichas[i]];
    _registrar(bien: armar.esCorrecta(elegidas), respuesta: elegidas.map((p) => p.chino).join(' '));
    _escuchar();
  }

  @override
  Widget build(BuildContext context) {
    final sigue = _resultado != null || widget.modo == ModoFrase.conocer;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: switch (widget.modo) {
              ModoFrase.conocer => _conocer(context),
              ModoFrase.escuchar => _escucharYElegir(context),
              ModoFrase.armar => _armarFrase(context),
            },
          ),
        ),
        if (sigue || widget.modo == ModoFrase.armar)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: sigue ? widget.onSiguiente : (_puestas.isEmpty ? null : _comprobar),
                child: Text(sigue ? widget.textoSiguiente ?? tr('Siguiente') : tr('Comprobar'),
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _conocer(BuildContext context) {
    final c = context.colores;
    final f = widget.frase;
    return Column(
      children: [
        const SizedBox(height: 28),
        if (f.tema case final tema?) Text(tema, style: TextStyle(fontSize: 13, color: c.suave)),
        const SizedBox(height: 18),
        Text(f.chino, textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, height: 1.3)),
        const SizedBox(height: 6),
        Text(f.pinyin, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: c.suave)),
        const SizedBox(height: 16),
        BotonEscuchar(onEscuchar: _escuchar, onLento: () => _escuchar(lento: true), sonando: _sonando),
        const SizedBox(height: 16),
        Text(f.traduccion,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        if (f.nota != null && !Idioma.ingles) ...[
          const SizedBox(height: 10),
          Text(f.nota!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.4, color: c.suave)),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _escucharYElegir(BuildContext context) {
    final c = context.colores;
    final pregunta = _pregunta!;
    final contestada = _resultado != null;

    EstadoOpcion estado(int i) {
      if (!contestada) return EstadoOpcion.normal;
      if (i == pregunta.correcta) return EstadoOpcion.correcta;
      if (i == _elegida) return EstadoOpcion.incorrecta;
      return EstadoOpcion.apagada;
    }

    return Column(
      children: [
        const SizedBox(height: 12),
        BotonEscuchar(onEscuchar: _escuchar, onLento: () => _escuchar(lento: true), sonando: _sonando),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: contestada
                  ? SolucionFrase(key: const ValueKey('solucion'), frase: pregunta.objetivo)
                  : Text(tr('¿Qué significa?'),
                      key: const ValueKey('pregunta'), style: TextStyle(fontSize: 16, color: c.suave)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < pregunta.opciones.length; i++) ...[
          BotonOpcion(
            alto: 56,
            estado: estado(i),
            onTap: () => _contestar(i),
            child: Text(pregunta.opciones[i].traduccion,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _armarFrase(BuildContext context) {
    final c = context.colores;
    final armar = _armar!;
    final resultado = _resultado;
    return Column(
      children: [
        const SizedBox(height: 20),
        Text(armar.objetivo.traduccion,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(tr('¿Cómo se dice en chino?'), style: TextStyle(fontSize: 13, color: c.suave)),
        const SizedBox(height: 16),
        FichasParaOrdenar(
          fichas: armar.fichas,
          puestas: _puestas,
          resultado: resultado,
          onTocar: resultado == null ? _tocarFicha : null,
        ),
        if (resultado != null) ...[
          Text(resultado ? tr('¡Así se dice!') : tr('Se dice así:'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: resultado ? ColoresRespuesta.bien(context) : ColoresRespuesta.mal(context),
              )),
          const SizedBox(height: 8),
          SolucionFrase(frase: armar.objetivo),
          const SizedBox(height: 8),
          BotonVoz(texto: armar.objetivo.chino, pinyin: armar.objetivo.silabas),
        ],
      ],
    );
  }
}

/// Fichas para poner en orden: arriba las que vas poniendo, abajo las que
/// quedan. Tocar una la pasa de un lado al otro.
class FichasParaOrdenar extends StatelessWidget {
  const FichasParaOrdenar(
      {super.key, required this.fichas, required this.puestas, required this.onTocar, this.resultado});

  final List<PalabraFrase> fichas;

  /// Posiciones en [fichas], en el orden en que se pusieron.
  final List<int> puestas;

  /// null cuando ya se comprobó: no se mueven, y las que sobran no se ven.
  final ValueChanged<int>? onTocar;
  final bool? resultado;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final tocar = onTocar;
    Widget lista(Iterable<int> cuales) => Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in cuales) _Ficha(pieza: fichas[i], onTap: tocar == null ? null : () => tocar(i)),
          ],
        );
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 80),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.tarjeta,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: switch (resultado) {
                true => ColoresRespuesta.bien(context),
                false => ColoresRespuesta.mal(context),
                null => c.bordeLienzo,
              },
              width: resultado == null ? 1.2 : 2,
            ),
          ),
          child: puestas.isEmpty
              ? Center(
                  child: Text(tr('Toca las palabras en orden'), style: TextStyle(fontSize: 13, color: c.tenue)),
                )
              : lista(puestas),
        ),
        const SizedBox(height: 16),
        if (tocar != null)
          lista([
            for (var i = 0; i < fichas.length; i++)
              if (!puestas.contains(i)) i,
          ]),
      ],
    );
  }
}

/// La frase completa: chino, pinyin y traducción.
class SolucionFrase extends StatelessWidget {
  const SolucionFrase({super.key, required this.frase});

  final Oracion frase;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(frase.chino, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26)),
        Text(frase.pinyin, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: c.suave)),
        Text(frase.traduccion,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: c.suave)),
      ],
    );
  }
}

/// Una ficha de «Armar la frase»: la palabra y su pinyin.
class _Ficha extends StatelessWidget {
  const _Ficha({required this.pieza, required this.onTap});

  final PalabraFrase pieza;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Material(
      color: c.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.bordeLienzo, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(pieza.chino, style: const TextStyle(fontSize: 22)),
              Text(pieza.pinyin, style: TextStyle(fontSize: 11, color: c.tenue)),
            ],
          ),
        ),
      ),
    );
  }
}
