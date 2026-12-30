// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_pregunta.dart — Una pregunta de palabra con cuatro opciones
//
// Suena la palabra, se ve escrita o se ve su significado, y se elige entre
// cuatro (datos/camino.dart, PreguntaCamino). Al contestar se ve la respuesta
// con su pinyin. La usan los pasos del camino y el simulacro.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/practica.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'ejercicio.dart';

class TarjetaPregunta extends StatefulWidget {
  const TarjetaPregunta({
    super.key,
    required this.pregunta,
    required this.onContestada,
    required this.onSiguiente,
  });

  final PreguntaCamino pregunta;
  final void Function(bool bien, int duracionMs) onContestada;

  /// Tocaste «Siguiente» (después de contestar).
  final VoidCallback onSiguiente;

  @override
  State<TarjetaPregunta> createState() => _TarjetaPreguntaState();
}

class _TarjetaPreguntaState extends State<TarjetaPregunta> {
  final Stopwatch _cronometro = Stopwatch()..start();
  bool _sonando = false;
  int? _elegida;

  Palabra get _palabra => widget.pregunta.objetivo;

  @override
  void initState() {
    super.initState();
    if (widget.pregunta.tipo.suena) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _escuchar();
      });
    }
  }

  Future<void> _escuchar({bool lento = false}) async {
    setState(() => _sonando = true);
    await Voz.decir(_palabra.palabra,
        pinyin: _palabra.pinyinPorCaracter, rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  void _contestar(int i) {
    if (_elegida != null) return;
    setState(() => _elegida = i);
    widget.onContestada(i == widget.pregunta.correcta, _cronometro.elapsedMilliseconds);
    if (!widget.pregunta.tipo.suena) _escuchar();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = widget.pregunta;
    final contestada = _elegida != null;

    EstadoOpcion estado(int i) {
      if (!contestada) return EstadoOpcion.normal;
      if (i == p.correcta) return EstadoOpcion.correcta;
      if (i == _elegida) return EstadoOpcion.incorrecta;
      return EstadoOpcion.apagada;
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 20),
                Text(p.tipo.opcionesSonSignificados ? tr('¿Qué significa?') : tr('¿Cómo se escribe?'),
                    style: TextStyle(fontSize: 14, color: c.suave)),
                const SizedBox(height: 14),
                SizedBox(
                  height: 150,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: contestada
                          ? _Respuesta(key: const ValueKey('respuesta'), palabra: _palabra)
                          : KeyedSubtree(key: const ValueKey('pregunta'), child: _enunciado()),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (p.tipo.opcionesSonSignificados)
                  for (var i = 0; i < p.opciones.length; i++) ...[
                    BotonOpcion(
                      alto: 56,
                      estado: estado(i),
                      onTap: () => _contestar(i),
                      child: Text(p.opciones[i].breve,
                          textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(height: 10),
                  ]
                else
                  for (var i = 0; i < p.opciones.length; i += 2) ...[
                    Row(
                      children: [
                        for (var j = i; j < i + 2; j++) ...[
                          if (j > i) const SizedBox(width: 10),
                          Expanded(
                            child: j >= p.opciones.length
                                ? const SizedBox()
                                : BotonOpcion(
                                    alto: 84,
                                    estado: estado(j),
                                    onTap: () => _contestar(j),
                                    child: Text(p.opciones[j].palabra,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: p.opciones[j].palabra.length > 2 ? 26 : 32)),
                                  ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ),
        // El lugar del botón se aparta desde el principio: así las opciones no
        // se mueven al contestar.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: contestada
                ? FilledButton(
                    onPressed: widget.onSiguiente,
                    child: Text(tr('Siguiente'), style: const TextStyle(fontSize: 16)),
                  )
                : null,
          ),
        ),
      ],
    );
  }

  Widget _enunciado() => switch (widget.pregunta.tipo) {
        TipoPregunta.oir || TipoPregunta.dictado => BotonEscuchar(
            onEscuchar: _escuchar,
            onLento: () => _escuchar(lento: true),
            sonando: _sonando,
          ),
        TipoPregunta.leer => Text(_palabra.palabra, style: TextStyle(fontSize: _palabra.palabra.length > 3 ? 48 : 64)),
        TipoPregunta.escoger => Text(_palabra.breve,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
      };
}

/// La palabra con su pinyin y lo que significa.
class _Respuesta extends StatelessWidget {
  const _Respuesta({super.key, required this.palabra});

  final Palabra palabra;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(palabra.palabra, style: const TextStyle(fontSize: 44, height: 1.25)),
          PinyinPorTonos(silabas: palabra.silabas, tamano: 19),
          const SizedBox(height: 4),
          Text(palabra.breve, style: TextStyle(fontSize: 15, color: context.colores.suave)),
        ],
      );
}
