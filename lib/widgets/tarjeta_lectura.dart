// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_lectura.dart — El texto corto de una unidad del camino
//
//   TarjetaLectura     → el texto en chino, solo. Al tocar una oración se oye y
//                        se ve su pinyin y lo que dice; arriba se puede pedir
//                        para todas, u oírlo completo. Con [soloOir] no se ve:
//                        solo suena.
//   TarjetaComprension → una pregunta de tres opciones, con el texto a la vista
//                        o, si aún no se lee, para volver a oírlo.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/modelos.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'ejercicio.dart';
import 'tarjeta_dialogo.dart' show InterruptorTexto;
import 'tarjeta_vidrio.dart';

class TarjetaLectura extends StatefulWidget {
  const TarjetaLectura({super.key, required this.lectura, required this.onSiguiente, this.soloOir = false});

  final LecturaCamino lectura;
  final VoidCallback onSiguiente;
  final bool soloOir;

  @override
  State<TarjetaLectura> createState() => _TarjetaLecturaState();
}

class _TarjetaLecturaState extends State<TarjetaLectura> {
  bool _conPinyin = false;
  bool _conTraduccion = false;

  /// Las que tocaste: se quedan con su ayuda.
  final Set<int> _abiertas = {};
  int? _sonando;

  /// Cada vez que se pide oír algo, lo anterior deja de seguir.
  int _turno = 0;

  @override
  void initState() {
    super.initState();
    if (widget.soloOir) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _todo();
      });
    }
  }

  @override
  void dispose() {
    _turno++;
    Voz.detener();
    super.dispose();
  }

  Future<void> _oir(Iterable<int> cuales, {bool lento = false}) async {
    final turno = ++_turno;
    for (final i in cuales) {
      setState(() => _sonando = i);
      final o = widget.lectura.oraciones[i];
      final siguio = await Voz.leerResaltando(o.chino,
          pinyin: o.silabas, alSonar: (_, _) {}, rapidez: lento ? Voz.velocidadLenta : null);
      if (!mounted || turno != _turno) return;
      if (!siguio) break;
    }
    setState(() => _sonando = null);
  }

  Future<void> _todo({bool lento = false}) =>
      _oir(Iterable.generate(widget.lectura.oraciones.length), lento: lento);

  void _tocar(int i) {
    _abiertas.add(i);
    _oir([i]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final l = widget.lectura;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Column(
              children: [
                Text(l.titulo,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    widget.soloOir
                        ? tr('Primero óyelo, las veces que quieras. El texto viene después.')
                        : tr('Léelo sin ayuda. Si una oración no se entiende, tócala.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.35, color: c.suave)),
                SizedBox(height: widget.soloOir ? 36 : 14),
                if (widget.soloOir) ...[
                  BotonEscuchar(
                      onEscuchar: _todo, onLento: () => _todo(lento: true), sonando: _sonando != null, tamano: 88),
                  const SizedBox(height: 16),
                  Text(
                      switch (_sonando) {
                        final i? => tr('Oración {0} de {1}', [i + 1, l.oraciones.length]),
                        null => tr('{0} oraciones', [l.oraciones.length]),
                      },
                      style: TextStyle(fontSize: 14, color: c.suave)),
                ] else ...[
                  TarjetaVidrio(
                    relleno: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, o) in l.oraciones.indexed)
                          Material(
                            color: _sonando == i ? c.sonando : Colors.transparent,
                            child: InkWell(
                              onTap: () => _tocar(i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(o.chino, style: const TextStyle(fontSize: 22, height: 1.4)),
                                    if (_conPinyin || _abiertas.contains(i))
                                      Text(o.pinyin, style: TextStyle(fontSize: 14, color: c.suave)),
                                    if (_conTraduccion || _abiertas.contains(i))
                                      Text(o.traduccion, style: TextStyle(fontSize: 14, height: 1.3, color: c.suave)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      BotonEscuchar(
                          onEscuchar: _todo, onLento: () => _todo(lento: true), sonando: _sonando != null, tamano: 52),
                      InterruptorTexto(
                          texto: tr('Pinyin'), activo: _conPinyin, onCambio: (si) => setState(() => _conPinyin = si)),
                      InterruptorTexto(
                          texto: tr('Traducción'),
                          activo: _conTraduccion,
                          onCambio: (si) => setState(() => _conTraduccion = si)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: widget.onSiguiente,
              child: Text(widget.soloOir ? tr('Ya lo oí') : tr('Ya lo leí'), style: const TextStyle(fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }
}

/// El texto en chino, en una tarjeta.
class TextoParaLeer extends StatelessWidget {
  const TextoParaLeer(this.chino, {super.key});

  final String chino;

  @override
  Widget build(BuildContext context) => TarjetaVidrio(
        relleno: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: SizedBox(
          width: double.infinity,
          child: Text(chino, style: const TextStyle(fontSize: 20, height: 1.5)),
        ),
      );
}

class TarjetaComprension extends StatefulWidget {
  const TarjetaComprension({
    super.key,
    required this.lectura,
    required this.pregunta,
    required this.onContestada,
    required this.onSiguiente,
    this.oida = false,
  });

  final LecturaCamino lectura;
  final PreguntaComprension pregunta;

  /// El texto se ve hasta contestar; antes, solo se oye.
  final bool oida;
  final void Function(bool bien, int duracionMs) onContestada;
  final VoidCallback onSiguiente;

  @override
  State<TarjetaComprension> createState() => _TarjetaComprensionState();
}

class _TarjetaComprensionState extends State<TarjetaComprension> {
  final Stopwatch _cronometro = Stopwatch()..start();
  int? _elegida;
  bool _sonando = false;

  @override
  void dispose() {
    if (widget.oida) Voz.detener();
    super.dispose();
  }

  Future<void> _oir({bool lento = false}) async {
    setState(() => _sonando = true);
    await Voz.leerResaltando(widget.lectura.chino,
        pinyin: widget.lectura.silabas, alSonar: (_, _) {}, rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  void _contestar(int i) {
    if (_elegida != null) return;
    if (widget.oida) Voz.detener();
    setState(() => _elegida = i);
    widget.onContestada(i == widget.pregunta.correcta, _cronometro.elapsedMilliseconds);
  }

  EstadoOpcion _estado(int i) => switch (_elegida) {
        null => EstadoOpcion.normal,
        _ when i == widget.pregunta.correcta => EstadoOpcion.correcta,
        final e when i == e => EstadoOpcion.incorrecta,
        _ => EstadoOpcion.apagada,
      };

  @override
  Widget build(BuildContext context) {
    final p = widget.pregunta;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              children: [
                if (widget.oida && _elegida == null)
                  BotonEscuchar(onEscuchar: _oir, onLento: () => _oir(lento: true), sonando: _sonando, tamano: 72)
                else
                  TextoParaLeer(widget.lectura.chino),
                const SizedBox(height: 18),
                Text(p.pregunta,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                for (final (i, o) in p.opciones.indexed) ...[
                  BotonOpcion(
                    alto: 54,
                    estado: _estado(i),
                    onTap: () => _contestar(i),
                    child: Text(o, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 15.5)),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: _elegida == null
                ? null
                : FilledButton(
                    onPressed: widget.onSiguiente,
                    child: Text(tr('Siguiente'), style: const TextStyle(fontSize: 16)),
                  ),
          ),
        ),
      ],
    );
  }
}
