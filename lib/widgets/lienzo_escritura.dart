// ─────────────────────────────────────────────────────────────────────────────
// lienzo_escritura.dart — Donde escribes el carácter con el dedo
//
// Capas (de abajo hacia arriba), cada una en su propio RepaintBoundary para
// que solo se repinte la que cambia:
//   1. Cuadrícula 米字格 y silueta gris del carácter (si no es de memoria),
//      dibujadas una vez en imagen (capa_fija.dart).
//   3. Pista roja del trazo esperado al equivocarte   (un instante)
//   4. Animación del trazo correcto (con silueta, o si fue al revés)
//   5. Destello verde al acertar
//   6. Tu tinta                                       (cada punto del dedo)
//   7. Aviso "al revés"                               (un instante)
//
// Cómo se evalúa cada trazo (ver evaluacion_trazo.dart):
//   - Al levantar el dedo, tu trazo se compara con la "mediana" (línea
//     central) del trazo que sigue: lugar y forma (DTW, ver dtw_helper.dart),
//     dirección punto por punto, ángulo si es recto, largo, y que no se
//     parezca más a uno de los trazos que faltan.
//   - Si pasa todo y va en el sentido correcto, es correcto. Si la forma está
//     bien pero va al revés, se te avisa y se muestra por dónde empieza.
//   - Los trazos deben hacerse en orden, como en la escritura real.
//
// Ajuste caligráfico (si está activo en Ajustes): un trazo correcto se
// transforma, con un rebote de resorte, en el trazo exacto del carácter
// (ver ajuste_trazo.dart). Puedes seguir escribiendo mientras se acomoda.
//
// Rendimiento:
//   - Se usa Listener (eventos crudos del dedo) en vez de GestureDetector:
//     no espera a que el dedo se mueva unos píxeles para empezar, así el
//     trazo arranca justo donde tocas.
//   - Cada punto solo avisa al ControladorTrazos; no se llama a setState, así
//     que el resto de la pantalla no se reconstruye mientras dibujas.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../datos/modelos.dart' show FalloTrazo;
import '../helpers/cache_trazos.dart';
import '../helpers/evaluacion_trazo.dart';
import '../helpers/sensaciones.dart';
import '../painters/capa_fija.dart';
import '../painters/fondo_caracter_painter.dart';
import '../painters/geometria.dart';
import '../painters/grid_painter.dart';
import '../painters/pincel_painter.dart';
import '../painters/pista_roja_painter.dart';
import '../painters/trazo_guia_painter.dart';
import '../tema.dart';
import '../idioma.dart';

class LienzoEscritura extends StatefulWidget {
  const LienzoEscritura({
    super.key,
    required this.caracter,
    required this.trazosSvg,
    required this.medianas,
    required this.conSilueta,
    required this.onCompletado,
    this.ajusteCaligrafico = true,
    this.onTrazoRechazado,
  });

  /// El carácter (se usa como clave de la caché de contornos).
  final String caracter;

  /// Contornos SVG de cada trazo y sus medianas (coordenadas de 1024×1024).
  final List<String> trazosSvg;
  final List<List<Offset>> medianas;

  /// true: muestra la silueta del carácter y anima el trazo correcto cuando te
  /// equivocas. false: de memoria, sin silueta ni animación.
  final bool conSilueta;

  /// Se llama al completar todos los trazos, con el número de errores.
  final ValueChanged<int> onCompletado;

  /// Se llama cuando un trazo no pasa: qué trazo tocaba, si fue «al revés»
  /// y tu trazo en coordenadas de make-me-a-hanzi (para «¿Ese trazo estaba
  /// bien?», ver datos/resumen_beta.dart).
  final void Function(int indice, bool alReves, List<Offset> puntos)? onTrazoRechazado;

  /// true: cada trazo correcto se acomoda en su forma caligráfica exacta.
  /// false: se queda tal como lo dibujaste.
  final bool ajusteCaligrafico;

  /// "Carácter" del resorte con el que se acomoda el trazo:
  ///   rigidez: más alta = más rápido (420 ≈ se asienta en ~0.35 s).
  ///   amortiguamiento: 1.0 = sin rebote; más bajo = rebota más
  ///   (0.62 ≈ se pasa un 8 % de su lugar y regresa una vez).
  static const double rigidezResorte = 420;
  static const double amortiguamientoResorte = 0.62;

  @override
  State<LienzoEscritura> createState() => LienzoEscrituraState();
}

class LienzoEscrituraState extends State<LienzoEscritura>
    with TickerProviderStateMixin {
  final ControladorTrazos _tinta = ControladorTrazos();

  /// Animación de la guía azul. Se crea en initState (no "perezosa"): si se
  /// creara la primera vez que se usa y eso fuera en dispose(), Flutter
  /// fallaría al buscar el TickerMode de un widget que ya se está quitando.
  late final AnimationController _guia;

  late List<Path> _contornos;
  int _siguienteTrazo = 0;
  int _errores = 0;
  bool _completo = false;
  bool _mostrarPista = false;
  bool _mostrarGuia = false;
  bool _destello = false;
  bool _avisoAlReves = false;
  int? _punteroActivo;

  /// Resortes de los trazos que se están acomodando (número de ajuste → animación).
  final Map<int, AnimationController> _resortes = {};

  // Medianas convertidas a píxeles; se recalculan solo si cambia el tamaño.
  Size _tamano = Size.zero;
  List<List<Offset>> _medianasLienzo = const [];

  final List<Timer> _temporizadores = [];

  /// Trazos que fallaste en esta tarjeta, en orden (van al historial).
  final List<FalloTrazo> _fallos = [];

  int get errores => _errores;
  bool get completo => _completo;
  List<FalloTrazo> get fallos => List.unmodifiable(_fallos);

  @override
  void initState() {
    super.initState();
    _guia = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _contornos = CacheTrazos.contornos(widget.caracter, widget.trazosSvg);
    _completo = widget.medianas.isEmpty; // sin datos de trazo: nada que dibujar
  }

  @override
  void didUpdateWidget(LienzoEscritura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.caracter != widget.caracter) {
      _contornos = CacheTrazos.contornos(widget.caracter, widget.trazosSvg);
      _tamano = Size.zero; // fuerza recalcular medianas
      reiniciar();
    }
  }

  @override
  void dispose() {
    _cancelarTemporizadores();
    _cancelarResortes();
    _guia.dispose();
    _tinta.dispose();
    super.dispose();
  }

  /// Borra lo dibujado y vuelve al primer trazo (botón ↻).
  void reiniciar() {
    _cancelarTemporizadores(); // que un borrado pendiente no toque lo nuevo
    _cancelarResortes();
    _tinta.limpiar();
    _guia.reset();
    _fallos.clear();
    setState(() {
      _siguienteTrazo = 0;
      _errores = 0;
      _completo = widget.medianas.isEmpty; // sin datos de trazo: nada que dibujar
      _mostrarPista = false;
      _mostrarGuia = false;
      _destello = false;
      _avisoAlReves = false;
    });
  }

  void _despues(Duration d, VoidCallback accion) {
    late final Timer t;
    t = Timer(d, () {
      _temporizadores.remove(t);
      if (mounted) accion();
    });
    _temporizadores.add(t);
  }

  /// Detiene los acomodos en curso (al reiniciar o salir). Sus futures no se
  /// completan al cancelarlos, así que no se cierran dos veces.
  void _cancelarResortes() {
    final resortes = _resortes.values.toList();
    _resortes.clear();
    for (final r in resortes) {
      r.dispose();
    }
  }

  void _cancelarTemporizadores() {
    for (final t in _temporizadores) {
      t.cancel();
    }
    _temporizadores.clear();
  }

  // ── Eventos del dedo ─────────────────────────────────────────────────────

  void _alTocar(PointerDownEvent e) {
    if (_completo || _punteroActivo != null) return; // un solo dedo a la vez
    _punteroActivo = e.pointer;
    _tinta.empezar(e.localPosition);
  }

  void _alMover(PointerMoveEvent e) {
    if (e.pointer != _punteroActivo) return;
    _tinta.agregar(e.localPosition);
  }

  void _alSoltar(PointerUpEvent e) {
    if (e.pointer != _punteroActivo) return;
    _punteroActivo = null;
    _evaluar();
  }

  void _alCancelar(PointerCancelEvent e) {
    if (e.pointer != _punteroActivo) return;
    _punteroActivo = null;
    _tinta.descartarActual();
  }

  // ── Evaluación ───────────────────────────────────────────────────────────

  void _evaluar() {
    final puntos = _tinta.puntosActuales;
    if (_siguienteTrazo >= _medianasLienzo.length) {
      _tinta.descartarActual();
      return;
    }
    // Un toque sin movimiento no cuenta ni como acierto ni como error.
    if (puntos.length < 2) {
      _tinta.descartarActual();
      return;
    }

    final resultado = EvaluacionTrazo.evaluar(
      puntos,
      _medianasLienzo[_siguienteTrazo],
      ancho: _tamano.width,
      pendientes: _medianasLienzo.sublist(_siguienteTrazo + 1),
    );

    if (resultado == ResultadoTrazo.correcto) {
      Sensaciones.trazoBien();
      _aceptarTrazo(_siguienteTrazo);
      _guia.reset();
      setState(() {
        _siguienteTrazo++;
        _mostrarGuia = false;
        _avisoAlReves = false;
        _destello = true;
        if (_siguienteTrazo >= _medianasLienzo.length) _completo = true;
      });
      _despues(const Duration(milliseconds: 300), () => setState(() => _destello = false));
      if (_completo) {
        Sensaciones.caracterCompleto();
        widget.onCompletado(_errores);
      }
    } else {
      Sensaciones.trazoMal();
      final alReves = resultado == ResultadoTrazo.alReves;
      // Al revés, la animación del trazo correcto se muestra también en modo
      // de memoria: es la forma más clara de enseñar por dónde empieza.
      final mostrarGuia = widget.conSilueta || alReves;
      _fallos.add(FalloTrazo(_siguienteTrazo, alReves: alReves));
      widget.onTrazoRechazado?.call(
        _siguienteTrazo,
        alReves,
        [for (final p in puntos) GeometriaLienzo.deLienzo(p, _tamano)],
      );
      setState(() {
        _errores++;
        _mostrarPista = true;
        _mostrarGuia = mostrarGuia;
        _avisoAlReves = alReves;
      });
      if (mostrarGuia) _guia.forward(from: 0);
      // El trazo equivocado se ve un instante y luego se borra. Si en ese
      // instante ya empezaste otro trazo, NO se toca (ese es el nuevo intento;
      // el equivocado ya desapareció al empezarlo).
      final trazoEquivocado = _tinta.numeroTrazo;
      _despues(const Duration(milliseconds: 450), () {
        if (_tinta.numeroTrazo == trazoEquivocado) _tinta.descartarActual();
        setState(() => _mostrarPista = false);
      });
      _despues(const Duration(milliseconds: 1800), () => setState(() {
            _mostrarGuia = false;
            _avisoAlReves = false;
          }));
    }
  }

  /// Deja el trazo [indice] en el lienzo: acomodándolo con el resorte en su
  /// forma caligráfica, o tal como lo dibujaste si el ajuste está apagado.
  void _aceptarTrazo(int indice) {
    if (!widget.ajusteCaligrafico || indice >= _contornos.length) {
      _tinta.aceptarActual();
      return;
    }
    final mediana = _medianasLienzo[indice];
    final id = _tinta.ajustarActual(
      GeometriaLienzo.pathALienzo(_contornos[indice], _tamano),
      mediana.first,
      mediana.last,
    );
    final resorte = AnimationController.unbounded(vsync: this);
    _resortes[id] = resorte;
    resorte.addListener(() => _tinta.moverAjuste(id, resorte.value));
    final fisica = SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: LienzoEscritura.rigidezResorte,
      ratio: LienzoEscritura.amortiguamientoResorte,
    );
    resorte.animateWith(SpringSimulation(fisica, 0, 1, 0)).whenComplete(() {
      if (_resortes.remove(id) == null) return; // se canceló al reiniciar
      resorte.dispose();
      _tinta.terminarAjuste(id);
    });
  }

  // ── Dibujo ───────────────────────────────────────────────────────────────

  /// ¿El trazo que toca empieza en la mitad de arriba del lienzo?
  bool get _empiezaArriba =>
      _siguienteTrazo < _medianasLienzo.length &&
      _medianasLienzo[_siguienteTrazo].first.dy < _tamano.height / 2;

  @override
  Widget build(BuildContext context) {
    final colores = context.colores;
    return LayoutBuilder(builder: (context, restricciones) {
      final tamano = restricciones.biggest;
      if (tamano != _tamano) {
        _tamano = tamano;
        _medianasLienzo = [
          for (final m in widget.medianas) GeometriaLienzo.trazoALienzo(m, tamano),
        ];
      }
      final hayTrazoPendiente = _siguienteTrazo < _contornos.length;

      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _alTocar,
        onPointerMove: _alMover,
        onPointerUp: _alSoltar,
        onPointerCancel: _alCancelar,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Cuadrícula y silueta: nunca cambian mientras escribes, así que se
            // dibujan una vez en imagen y en cada cuadro solo se copian
            // (painters/capa_fija.dart): menos batería al practicar.
            RepaintBoundary(
              child: CapaFija(
                clave: (widget.conSilueta, _contornos, colores.oscuro),
                pintor: PintoresJuntos([
                  GridPainter(color: colores.cuadricula),
                  if (widget.conSilueta) FondoCaracterPainter(_contornos, color: colores.silueta),
                ]),
              ),
            ),
            if (hayTrazoPendiente)
              RepaintBoundary(
                child: AnimatedOpacity(
                  opacity: _mostrarPista ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: CustomPaint(painter: PistaRojaPainter(_contornos[_siguienteTrazo], color: colores.mal)),
                ),
              ),
            if (_mostrarGuia && _siguienteTrazo < _medianasLienzo.length)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _guia,
                  builder: (context, _) => CustomPaint(
                    painter: TrazoGuiaPainter(
                      color: colores.guia,
                      puntos: _medianasLienzo[_siguienteTrazo],
                      progreso: Curves.easeInOut.transform(_guia.value),
                    ),
                  ),
                ),
              ),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _destello ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: ColoredBox(color: colores.bien.withValues(alpha: 0.12)),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: PincelPainter(_tinta, color: colores.trazo))),
            // En la orilla contraria a donde empieza el trazo: que no tape
            // justo la flecha de la que habla.
            Positioned(
              top: _empiezaArriba ? null : 10,
              bottom: _empiezaArriba ? 10 : null,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _avisoAlReves ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Center(child: _AvisoAlReves()),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Pastilla "Al revés" que aparece en una orilla del lienzo.
class _AvisoAlReves extends StatelessWidget {
  const _AvisoAlReves();

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: c.hoja,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.mal.withValues(alpha: 0.35)),
        boxShadow: [BoxShadow(color: c.sombra, blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.undo_rounded, size: 16, color: c.mal),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              tr('Al revés: empieza donde inicia la flecha'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.mal),
            ),
          ),
        ],
      ),
    );
  }
}
