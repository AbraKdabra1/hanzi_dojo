// ─────────────────────────────────────────────────────────────────────────────
// pantalla_paso.dart — Un paso de una unidad del camino
//
// Va sacando las fichas que arma datos/camino.dart (armarPaso), una por
// pantalla: el diálogo, una palabra nueva, una pregunta, un punto de
// gramática, una oración, un carácter, tu parte del diálogo o la lectura. Lo
// que fallas vuelve a salir unas fichas después; en la prueba, no: ahí se
// cuenta.
//
// Cada respuesta se guarda en cuanto la das. El paso cuenta como hecho al
// llegar al final; si sales antes, se vuelve a empezar (son cortos).
//
// La prueba abre la flor con 8 de 10, aunque no hayas hecho los demás pasos:
// así se salta una unidad que ya sabes.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../datos/practica.dart';
import '../datos/repositorio.dart';
import '../datos/repositorio_camino.dart';
import '../datos/repositorio_practica.dart';
import '../datos/sesion_estudio.dart' show conSiluetaPara;
import '../datos/srs.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_dialogo.dart';
import '../widgets/tarjeta_escribir.dart';
import '../widgets/tarjeta_frase.dart';
import '../widgets/tarjeta_gramatica.dart';
import '../widgets/tarjeta_lectura.dart';
import '../widgets/tarjeta_parrafo.dart';
import '../widgets/tarjeta_palabra.dart';
import '../widgets/tarjeta_pregunta.dart';
import '../widgets/tarjeta_teclado.dart';
import '../widgets/velocidad_voz.dart';

class PantallaPaso extends StatefulWidget {
  const PantallaPaso({super.key, required this.unidad, required this.paso});

  final Unidad unidad;
  final PasoUnidad paso;

  @override
  State<PantallaPaso> createState() => _PantallaPasoState();
}

class _PantallaPasoState extends State<PantallaPaso> {
  late final Repositorio _repo = DatosApp.de(context);
  final _azar = Random();

  ContenidoUnidad? _contenido;
  Map<int, Radical?> _radicales = const {};
  bool _ajusteCaligrafico = true;

  final List<Ficha> _cola = [];
  int _hechas = 0;

  /// La ficha en pantalla: su clave (cada una empieza limpia, aunque se
  /// repita) y cómo te fue (null: aún no contestas).
  Key _clave = UniqueKey();
  bool? _bien;
  bool _guardando = false;

  /// Sin teclado chino: las oraciones por escribir se arman con fichas.
  bool _conFichas = false;

  /// En la prueba: aciertos y lo que fallaste.
  int _aciertos = 0;
  final List<String> _fallos = [];

  bool _terminado = false;

  /// La flor se acaba de abrir.
  bool _seAbrio = false;

  /// Lo que sigue al terminar.
  Unidad? _sigue;

  /// Lo que ya habías escrito en su párrafo.
  String _parrafo = '';

  bool get _esPrueba => widget.paso == PasoUnidad.prueba;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  @override
  void dispose() {
    Voz.detener();
    super.dispose();
  }

  Future<void> _cargar() async {
    final contenido = await _repo.contenidoDeUnidad(widget.unidad.id);
    final ajuste = await _repo.ajusteCaligrafico();
    final radicales = widget.paso == PasoUnidad.escribir
        ? {for (final c in contenido.caracteres) c.id: await _repo.radical(c.radical)}
        : const <int, Radical?>{};
    final parrafo = widget.paso == PasoUnidad.leer ? await _repo.parrafoEscrito(widget.unidad.id) : '';
    if (!mounted) return;
    setState(() {
      _contenido = contenido;
      _parrafo = parrafo;
      _ajusteCaligrafico = ajuste;
      _radicales = radicales;
      _cola
        ..clear()
        ..addAll(armarPaso(widget.paso, contenido, _azar));
      _hechas = 0;
      _aciertos = 0;
      _fallos.clear();
      _terminado = false;
      _clave = UniqueKey();
      _bien = null;
    });
  }

  // ── Respuestas ───────────────────────────────────────────────────────────

  static bool _toca(Progreso? p) => p == null || p.vecesVisto == 0 || !p.proximoRepaso.isAfter(DateTime.now());

  Future<void> _contestada(FichaPregunta f, bool bien, int ms) async {
    _bien = bien;
    final p = f.pregunta.objetivo;
    if (!bien) _fallos.add('${p.palabra} · ${p.breve}');
    // Una palabra se califica una vez; las demás respuestas solo se anotan.
    if (f.registra && _toca(p.progreso)) {
      await _repo.registrarPalabra(p, bien ? Calificacion.medio : Calificacion.dificil, duracionMs: ms);
    } else {
      await _repo.anotarEnCamino('palabra:${p.palabra}', correcto: bien, duracionMs: ms);
    }
  }

  Future<void> _oracionContestada(OracionCamino o, bool bien, int ms) async {
    _bien = bien;
    if (!bien) _fallos.add('${o.chino} · ${o.traduccion}');
    await _repo.anotarEnCamino('oracion:${o.id}', correcto: bien, duracionMs: ms);
  }

  Future<void> _escrito(Caracter c, Calificacion nota, DetallePractica detalle) async {
    if (_guardando) return;
    _guardando = true;
    try {
      _bien = nota.aprobado;
      await _repo.registrarRespuesta(c, nota, detalle: detalle);
      if (mounted) _avanzar();
    } finally {
      _guardando = false;
    }
  }

  /// Las partículas no se preguntan con opciones: entran a tus repasos al
  /// conocerlas.
  void _conocida(Palabra p) {
    if (p.esParticula && _toca(p.progreso)) _repo.registrarPalabra(p, Calificacion.medio);
    _avanzar();
  }

  void _avanzar() {
    final f = _cola.removeAt(0);
    _hechas++;
    if (f.sePregunta && _bien == true) _aciertos++;
    if (f.sePregunta && _bien == false && !_esPrueba) {
      // La palabra ya se calificó: al repetirla solo se practica.
      _cola.insert(min(3, _cola.length), f is FichaPregunta ? FichaPregunta(f.pregunta) : f);
    }
    setState(() {
      _bien = null;
      _clave = UniqueKey();
    });
    if (_cola.isEmpty) _terminar();
  }

  Future<void> _terminar() async {
    final aprobo = !_esPrueba || _aciertos >= aciertosDePrueba;
    if (aprobo) await _repo.terminarPaso(widget.unidad.id, widget.paso);
    final camino = await _repo.camino();
    if (!mounted) return;
    setState(() {
      _seAbrio = _esPrueba && aprobo && !widget.unidad.terminada;
      _sigue = camino.actual;
      _terminado = true;
    });
  }

  void _ir(Unidad u, PasoUnidad paso) => Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => PantallaPaso(unidad: u, paso: paso)),
      );

  // ── En pantalla ──────────────────────────────────────────────────────────

  String get _donde {
    final f = _cola.firstOrNull;
    final que = switch (f) {
      FichaPalabra(:final palabra) => palabra.palabra,
      FichaPregunta(:final pregunta) => pregunta.objetivo.palabra,
      FichaGramatica(:final punto) => punto.estructura,
      FichaOracion(:final oracion) || FichaTeclado(:final oracion) => oracion.chino,
      FichaEscribir(:final caracter) => caracter.caracter,
      FichaLectura(:final lectura) => lectura.titulo,
      FichaParrafo(:final parrafo) => parrafo.consigna,
      FichaComprension(:final pregunta) => pregunta.pregunta,
      FichaDialogo() || FichaDecir() => tr('el diálogo'),
      null => '',
    };
    return tr('Camino · HSK {0}, unidad {1} «{2}» · {3}: {4}',
        [widget.unidad.nivel, widget.unidad.numero, widget.unidad.titulo, widget.paso.nombre, que]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final u = widget.unidad;
    final f = _cola.firstOrNull;
    return FondoTintaChina(
      ramaAnimada: _seAbrio,
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: widget.paso.nombre,
          subtitulo: tr('Unidad {0} · {1}', [u.numero, u.titulo]),
          acciones: [if (f != null) ...[const BotonVelocidad(), BotonReportar(donde: () => _donde)]],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (!_terminado)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
                  child: Semantics(
                    label: tr('Avance de la ronda'),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: _cola.isEmpty ? 0 : _hechas / (_hechas + _cola.length)),
                      duration: const Duration(milliseconds: 350),
                      builder: (_, valor, _) => LinearProgressIndicator(
                        value: valor,
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: c.separador,
                        color: c.tinta,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _terminado
                    ? _fin()
                    : f == null
                        ? Center(child: CircularProgressIndicator(color: c.icono))
                        : KeyedSubtree(key: _clave, child: _ficha(f)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ficha(Ficha f) {
    final contenido = _contenido!;
    return switch (f) {
      FichaDialogo() =>
        TarjetaDialogo(titulo: contenido.tituloDialogo, dialogo: contenido.dialogo, onSiguiente: _avanzar),
      FichaPalabra(:final palabra) => TarjetaPalabra(
          palabra: palabra,
          onConocido: () => _conocida(palabra),
          onCalificar: (_, _) async {},
        ),
      FichaPregunta(:final pregunta) => TarjetaPregunta(
          pregunta: pregunta,
          onContestada: (bien, ms) => _contestada(f, bien, ms),
          onSiguiente: _avanzar,
        ),
      FichaGramatica(:final punto) => TarjetaGramatica(punto: punto, onSiguiente: _avanzar),
      FichaOracion(:final oracion, :final armar, :final otras) => TarjetaFrase(
          frase: oracion,
          todas: otras,
          modo: armar ? ModoFrase.armar : ModoFrase.escuchar,
          onContestada: (bien, _, ms) => _oracionContestada(oracion, bien, ms),
          onSiguiente: _avanzar,
        ),
      FichaTeclado(:final oracion, :final otras) when _conFichas => TarjetaFrase(
          frase: oracion,
          todas: otras,
          modo: ModoFrase.armar,
          onContestada: (bien, _, ms) => _oracionContestada(oracion, bien, ms),
          onSiguiente: _avanzar,
        ),
      FichaTeclado(:final oracion) => TarjetaTeclado(
          frase: oracion,
          onContestada: (bien, _, ms) => _oracionContestada(oracion, bien, ms),
          onSiguiente: _avanzar,
          onConFichas: () => setState(() => _conFichas = true),
        ),
      FichaLectura(:final lectura, :final soloOir) =>
        TarjetaLectura(lectura: lectura, soloOir: soloOir, onSiguiente: _avanzar),
      FichaParrafo(:final lectura, :final parrafo) => TarjetaParrafo(
          parrafo: parrafo,
          modelo: lectura,
          escrito: _parrafo,
          onGuardar: (texto) => _repo.guardarParrafo(lectura.unidad, texto),
          onSiguiente: () {
            _repo.anotarEnCamino('parrafo:${lectura.unidad}', correcto: true);
            _avanzar();
          },
        ),
      FichaComprension(:final lectura, :final pregunta, :final oida) => TarjetaComprension(
          lectura: lectura,
          pregunta: pregunta,
          oida: oida,
          onContestada: (bien, ms) {
            _bien = bien;
            _repo.anotarEnCamino('lectura:${lectura.unidad}:${pregunta.id}', correcto: bien, duracionMs: ms);
          },
          onSiguiente: _avanzar,
        ),
      FichaEscribir(:final caracter, :final conocer) => TarjetaEscribir(
          caracter: caracter,
          radical: _radicales[caracter.id],
          ajusteCaligrafico: _ajusteCaligrafico,
          conSilueta: conSiluetaPara(caracter.progreso, recienVisto: !conocer),
          onConocido: conocer ? _avanzar : null,
          onCalificar: (nota, detalle) => _escrito(caracter, nota, detalle),
        ),
      FichaDecir(:final papel) => TarjetaDecir(
          dialogo: contenido.dialogo,
          papel: papel,
          onDicha: (l) => _repo.anotarEnCamino('decir:${l.id}', correcto: true),
          onSiguiente: _avanzar,
        ),
    };
  }

  Widget _fin() {
    void salir() => Navigator.maybePop(context);
    final sigue = _sigue;
    final pasoSiguiente = sigue?.siguiente;
    final haySiguiente = sigue != null && pasoSiguiente != null;
    final mismaUnidad = sigue?.id == widget.unidad.id;

    if (_esPrueba && _aciertos < aciertosDePrueba) {
      return SingleChildScrollView(
        child: MensajeCentrado(
          simbolo: '练',
          titulo: tr('{0} de {1}', [_aciertos, preguntasDePrueba]),
          texto: [
            tr('Con {0} se abre la flor. Esto es lo que falló:', [aciertosDePrueba]),
            _fallos.join('\n'),
          ].join('\n\n'),
          acciones: [
            OutlinedButton(onPressed: salir, child: Text(tr('Terminar'))),
            FilledButton(onPressed: _cargar, child: Text(tr('Repetir la prueba'))),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: MensajeCentrado(
        simbolo: _esPrueba ? widget.unidad.caracter : '好',
        titulo: _seAbrio ? tr('Se abrió la flor') : tr('{0}: listo', [widget.paso.nombre]),
        texto: [
          if (_esPrueba) tr('{0} de {1}', [_aciertos, preguntasDePrueba]),
          if (_seAbrio) tr('Ya puedes: {0}.', [widget.unidad.meta]),
          if (haySiguiente)
            mismaUnidad
                ? tr('Sigue «{0}». Puedes parar aquí: no se pierde nada.', [pasoSiguiente.nombre])
                : sigue.nivel == widget.unidad.nivel
                    ? tr('Sigue la unidad {0}: {1}.', [sigue.numero, sigue.titulo])
                    : tr('Sigue HSK {0}, unidad {1}: {2}.', [sigue.nivel, sigue.numero, sigue.titulo]),
        ].join('\n\n'),
        acciones: [
          OutlinedButton(onPressed: salir, child: Text(tr('Terminar'))),
          if (haySiguiente)
            FilledButton(
              onPressed: () => _ir(sigue, pasoSiguiente),
              child: Text(mismaUnidad ? tr('Seguir') : tr('Unidad {0}', [sigue.numero])),
            ),
        ],
      ),
    );
  }
}
