// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_palabra.dart — Una tarjeta para reconocer una palabra
//
//   1. Ves la palabra y tratas de recordar cómo se lee y qué significa.
//   2. «Mostrar» → pinyin por tonos, significado (el corto delante, si está en
//      el camino), la grabación y de qué caracteres está hecha.
//   3. Te calificas: Difícil / Medio / Fácil (debajo de cada botón, cuándo
//      volverá a salir).
// La primera vez que la ves no hay nada que recordar: sale ya con todo a la
// vista y solo sigues; se pregunta unas tarjetas después.
//
// La usan pantalla_vocabulario.dart y pantalla_sesion.dart. Cada tarjeta lleva
// su propia Key.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../datos/practica.dart';
import '../datos/srs.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'comunes.dart';
import 'ejercicio.dart';
import 'tarjeta_vidrio.dart';

class TarjetaPalabra extends StatefulWidget {
  const TarjetaPalabra({super.key, required this.palabra, required this.onCalificar, this.onConocido});

  final Palabra palabra;

  /// Te calificaste; mientras guarda (el Future), los botones se desactivan.
  final Future<void> Function(Calificacion c, int duracionMs) onCalificar;

  /// No es null si es la primera vez que la ves: en vez de calificarte, solo
  /// sigues.
  final VoidCallback? onConocido;

  @override
  State<TarjetaPalabra> createState() => _TarjetaPalabraState();
}

class _TarjetaPalabraState extends State<TarjetaPalabra> {
  late bool _revelada = widget.onConocido != null;
  bool _guardando = false;
  List<Caracter> _componentes = const [];
  final Stopwatch _cronometro = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    if (_revelada) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _alMostrar();
      });
    }
  }

  void _mostrar() {
    setState(() => _revelada = true);
    _alMostrar();
  }

  /// Suena y se buscan sus caracteres.
  Future<void> _alMostrar() async {
    final p = widget.palabra;
    Voz.decir(p.palabra, pinyin: p.pinyinPorCaracter);
    final repo = DatosApp.de(context);
    final componentes = <Caracter>[];
    for (final r in p.palabra.runes) {
      final c = await repo.caracterPorTexto(String.fromCharCode(r));
      if (c != null && !componentes.any((x) => x.id == c.id)) componentes.add(c);
    }
    if (mounted) setState(() => _componentes = componentes);
  }

  Future<void> _calificar(Calificacion c) async {
    if (_guardando) return;
    setState(() => _guardando = true);
    try {
      await widget.onCalificar(c, _cronometro.elapsedMilliseconds);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palabra;
    final c = context.colores;
    final ahora = DateTime.now();
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: TarjetaVidrio(
              relleno: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              onTap: _revelada ? null : _mostrar,
              child: Column(
                children: [
                  // Las del camino ya van por unidades.
                  if (p.breveEs == null) EtiquetaNivel(nivel: p.nivelHsk),
                  const SizedBox(height: 16),
                  Text(p.palabra,
                      textAlign: TextAlign.center, style: TextStyle(fontSize: p.palabra.length > 3 ? 48 : 64)),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _revelada
                        ? _reverso(context, p)
                        : Padding(
                            key: const ValueKey('frente'),
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Text(tr('¿Cómo se lee y qué significa?'),
                                style: TextStyle(fontSize: 15, color: c.suave)),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: _revelada && widget.onConocido == null
              ? Row(
                  children: [
                    for (final cal in Calificacion.values) ...[
                      if (cal != Calificacion.dificil) const SizedBox(width: 10),
                      Expanded(
                        child: _BotonNota(
                          etiqueta: cal.etiqueta,
                          detalle: cuandoVuelve(p.progreso, cal, ahora),
                          onTap: _guardando ? null : () => _calificar(cal),
                        ),
                      ),
                    ],
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: widget.onConocido ?? _mostrar,
                    child: Text(widget.onConocido == null ? tr('Mostrar') : tr('Siguiente'),
                        style: const TextStyle(fontSize: 16)),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _reverso(BuildContext context, Palabra p) {
    final c = context.colores;
    return Column(
      key: const ValueKey('reverso'),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: PinyinPorTonos(silabas: p.silabas, tamano: 26)),
            const SizedBox(width: 12),
            BotonVoz(texto: p.palabra, pinyin: p.pinyinPorCaracter),
          ],
        ),
        const SizedBox(height: 12),
        if (p.breveEs != null) ...[
          Text(p.breve,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, height: 1.3)),
          const SizedBox(height: 6),
        ],
        if (p.breve != p.significado || p.breveEs == null)
          Text.rich(
            TextSpan(children: [
              if (!p.significadoEnIdioma)
                TextSpan(text: 'EN  ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.tenue)),
              TextSpan(text: p.significado),
            ]),
            textAlign: TextAlign.center,
            style: p.breveEs == null
                ? TextStyle(fontSize: 17, height: 1.35, color: c.tinta)
                : TextStyle(fontSize: 14, height: 1.35, color: c.suave),
          ),
        if (p.forma != p.palabra) ...[
          const SizedBox(height: 6),
          Text(tr('En la lista oficial: {0}', [p.forma.replaceAll('|', ' / ')]),
              style: TextStyle(fontSize: 12, color: c.tenue)),
        ],
        if (_componentes.length > 1) ...[
          const SizedBox(height: 16),
          Divider(color: c.separador),
          const SizedBox(height: 8),
          for (final car in _componentes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(width: 40, child: Text(car.caracter, style: const TextStyle(fontSize: 24))),
                  SizedBox(width: 64, child: Text(car.pinyin, style: TextStyle(fontSize: 14, color: c.suave))),
                  Expanded(
                    child: Text(car.significado,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.suave)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// Botón de calificación con "cuándo vuelve" debajo.
class _BotonNota extends StatelessWidget {
  const _BotonNota({required this.etiqueta, required this.detalle, required this.onTap});

  final String etiqueta;
  final String detalle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.tarjeta,
        side: BorderSide(color: c.bordeLienzo, width: 1.2),
        padding: const EdgeInsets.symmetric(vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(etiqueta,
              style: TextStyle(color: c.tinta, fontWeight: FontWeight.w700)),
          Text(detalle, style: TextStyle(fontSize: 11, color: c.suave)),
        ],
      ),
    );
  }
}
