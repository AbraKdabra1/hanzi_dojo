// ─────────────────────────────────────────────────────────────────────────────
// pantalla_sesion.dart — «Continuar»: lo que toca hoy, sin elegir nada
//
// Una ronda mezcla caracteres para escribir, palabras para reconocer y frases:
// los repasos vencidos y algo nuevo de cada cosa (datos/sesion_diaria.dart
// decide qué y en qué orden). Mientras sigues el camino solo trae repasos: lo
// nuevo sale de las unidades. Las tarjetas son las mismas de la práctica libre
// (widgets/tarjeta_escribir.dart, tarjeta_palabra.dart y tarjeta_frase.dart).
//
// Cada respuesta se guarda en cuanto la das: se puede salir en cualquier
// momento sin perder nada. Al terminar la ronda, si queda más se puede seguir;
// si ya no, se puede pedir otra tanda de cosas nuevas.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/frases.dart';
import '../datos/modelos.dart';
import '../datos/practica.dart';
import '../datos/reporte.dart' show TipoReporte;
import '../datos/repositorio.dart';
import '../datos/repositorio_diario.dart';
import '../datos/repositorio_frases.dart';
import '../datos/repositorio_practica.dart';
import '../datos/sesion_diaria.dart';
import '../datos/sesion_estudio.dart' show conSiluetaPara;
import '../datos/srs.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_escribir.dart';
import '../widgets/tarjeta_frase.dart';
import '../widgets/tarjeta_palabra.dart';
import '../widgets/velocidad_voz.dart';
import 'pantalla_reporte.dart';

class PantallaSesion extends StatefulWidget {
  const PantallaSesion({super.key, this.plan, this.despues});

  /// Solo esto (los repasos del día, o las palabras de una unidad). null: lo
  /// que toca hoy.
  final PlanDiario? plan;

  /// Lo que sigue al terminar («Unidad 3»): se ofrece al final y, si lo
  /// eliges, la pantalla regresa true.
  final String? despues;

  @override
  State<PantallaSesion> createState() => _PantallaSesionState();
}

/// Lo que se está mostrando: la tarjeta de la cola y su contenido (uno de los
/// tres).
class _Vista {
  _Vista(this.tarjeta, {this.caracter, this.radical, this.palabra, this.frase});

  final Tarjeta tarjeta;
  final Caracter? caracter;
  final Radical? radical;
  final Palabra? palabra;
  final Frase? frase;

  /// Cada tarjeta empieza limpia, aunque se repita lo mismo.
  final clave = GlobalKey<TarjetaEscribirState>();
  final otraClave = UniqueKey();

  /// Lo que contestaste en una frase (se avanza al tocar «Siguiente»).
  Calificacion? respuesta;

  Progreso? get progreso => caracter?.progreso ?? palabra?.progreso ?? frase?.progreso;

  /// Nunca lo habías contestado.
  bool get nuevo => progreso == null || progreso!.vecesVisto == 0;

  String get donde {
    final c = caracter, p = palabra, f = frase;
    if (c != null) return tr('Carácter {0} ({1}) · {2}', [c.caracter, c.pinyin, nombreDeNivel(c.nivelHsk)]);
    if (p != null) return tr('Vocabulario · palabra {0} ({1}) · {2}', [p.palabra, p.pinyin, nombreDeNivel(p.nivelHsk)]);
    return tr('Frase esencial: {0} ({1})', [f!.chino, f.pinyin]);
  }
}

class _PantallaSesionState extends State<PantallaSesion> {
  late final Repositorio _repo = DatosApp.de(context);

  SesionDiaria? _sesion;

  /// null: cargando, o terminó la ronda ([_queda] ya no es null).
  _Vista? _vista;

  /// Lo que queda para hoy al terminar la ronda.
  PlanDiario? _queda;

  /// Había algo que hacer al abrir (si no, se dice que todo está al día).
  bool _huboRonda = false;
  final Set<Elemento> _vistos = {};
  List<Frase> _frases = const [];
  bool _ajusteCaligrafico = true;
  bool _avanzando = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _ajusteCaligrafico = await _repo.ajusteCaligrafico();
      _frases = await _repo.frases();
      await _empezar(widget.plan ?? await _repo.planDelDia());
    });
  }

  /// Lo que falta: de [PantallaSesion.plan] lo que no cupo en la ronda, o lo
  /// que quede de hoy.
  Future<PlanDiario> _loQueQueda() async {
    final plan = widget.plan;
    if (plan == null) return _repo.planDelDia();
    return PlanDiario(repasos: [for (final e in plan.repasos) if (!_vistos.contains(e)) e], nuevos: const []);
  }

  @override
  void dispose() {
    Voz.detener();
    super.dispose();
  }

  Future<void> _empezar(PlanDiario plan) async {
    if (!mounted) return;
    _sesion = SesionDiaria(plan);
    _huboRonda = _huboRonda || !plan.alDia;
    setState(() => _queda = null);
    await _mostrarActual();
  }

  /// Carga la tarjeta que toca. Mientras llega se sigue viendo la anterior.
  Future<void> _mostrarActual() async {
    final sesion = _sesion!;
    _Vista? vista;
    while (vista == null) {
      final t = sesion.actual;
      if (t == null) break;
      _vistos.add(t.elemento);
      vista = await _cargar(t);
      if (vista == null) sesion.saltar();
    }
    final queda = vista == null ? await _loQueQueda() : null;
    if (!mounted) return;
    setState(() {
      _vista = vista;
      _queda = queda;
    });
  }

  /// null si ya no existe en el contenido.
  Future<_Vista?> _cargar(Tarjeta t) async {
    final id = t.elemento.id;
    switch (t.elemento.habilidad) {
      case Habilidad.escribir:
        final c = await _repo.caracter(id);
        return c == null ? null : _Vista(t, caracter: c, radical: await _repo.radical(c.radical));
      case Habilidad.reconocer:
        final p = await _repo.palabra(id);
        return p == null ? null : _Vista(t, palabra: p);
      case Habilidad.frase:
        final f = await _repo.frase(id);
        return f == null ? null : _Vista(t, frase: f);
    }
  }

  /// Un doble toque no avanza dos veces.
  Future<void> _avanzar(Future<void> Function() accion) async {
    if (_avanzando) return;
    _avanzando = true;
    try {
      await accion();
      if (mounted) await _mostrarActual();
    } finally {
      _avanzando = false;
    }
  }

  Future<void> _conocido() => _avanzar(() async => _sesion!.conocido());

  Future<void> _calificada(_Vista v, Calificacion c, Future<void> Function() guardar) => _avanzar(() async {
        await guardar();
        _sesion!.contestada(c, eraNuevo: v.nuevo);
      });

  void _fraseContestada(_Vista v, bool bien, String respuesta, int ms) {
    final c = calificacionFrase(bien: bien);
    v.respuesta = c;
    _repo.registrarFrase(v.frase!, c, respuesta: respuesta, duracionMs: ms);
  }

  @override
  Widget build(BuildContext context) {
    final v = _vista;
    final c = context.colores;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: switch (v?.tarjeta.elemento.habilidad) {
            Habilidad.escribir => tr('Escribir'),
            Habilidad.reconocer => tr('Palabra'),
            Habilidad.frase => tr('Frase'),
            null => tr('Hoy'),
          },
          subtitulo: v == null ? null : (v.tarjeta.conocer ? tr('Nuevo') : (v.nuevo ? null : tr('Repaso'))),
          acciones: [
            if (v != null) const BotonVelocidad(),
            if (v != null)
              IconButton(
                icon: Icon(Icons.flag_outlined, color: c.icono),
                tooltip: tr('Reportar un error'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaReporte(tipo: TipoReporte.contenido, donde: v.donde),
                  ),
                ),
              ),
            if (v?.caracter != null)
              IconButton(
                icon: Icon(Icons.refresh, color: c.icono),
                tooltip: tr('Reiniciar trazos'),
                onPressed: () => v!.clave.currentState?.reiniciar(),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (v != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
                  child: Semantics(
                    label: tr('Avance de la ronda'),
                    value: '${(_sesion!.avance * 100).round()} %',
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: _sesion!.avance),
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
                child: v != null
                    ? _tarjeta(v)
                    : (_queda == null
                        ? Center(child: CircularProgressIndicator(color: c.icono))
                        : _fin(_sesion!, _queda!)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tarjeta(_Vista v) {
    final conocer = v.tarjeta.conocer;
    final caracter = v.caracter;
    if (caracter != null) {
      return TarjetaEscribir(
        key: v.clave,
        caracter: caracter,
        radical: v.radical,
        ajusteCaligrafico: _ajusteCaligrafico,
        conSilueta: conSiluetaPara(v.progreso, recienVisto: v.tarjeta.recienVisto),
        onConocido: conocer ? _conocido : null,
        onCalificar: (nota, detalle) =>
            _calificada(v, nota, () => _repo.registrarRespuesta(caracter, nota, detalle: detalle)),
      );
    }
    final palabra = v.palabra;
    if (palabra != null) {
      return TarjetaPalabra(
        key: v.otraClave,
        palabra: palabra,
        onConocido: conocer ? _conocido : null,
        onCalificar: (nota, ms) =>
            _calificada(v, nota, () => _repo.registrarPalabra(palabra, nota, duracionMs: ms)),
      );
    }
    // Una frase se oye la primera vez y después se alterna: oírla, armarla…
    final veces = v.progreso?.vecesVisto ?? 0;
    return TarjetaFrase(
      key: v.otraClave,
      frase: v.frase!,
      todas: _frases,
      modo: conocer ? ModoFrase.conocer : (veces.isEven ? ModoFrase.escuchar : ModoFrase.armar),
      onContestada: (bien, respuesta, ms) => _fraseContestada(v, bien, respuesta, ms),
      onSiguiente: () => conocer ? _conocido() : _calificada(v, v.respuesta!, () async {}),
    );
  }

  Widget _fin(SesionDiaria sesion, PlanDiario queda) {
    final hechas = [
      if (sesion.repasados > 0)
        sesion.repasados == 1 ? tr('1 repaso') : tr('{0} repasos', [sesion.repasados]),
      if (sesion.nuevos > 0) sesion.nuevos == 1 ? tr('1 nuevo') : tr('{0} nuevos', [sesion.nuevos]),
    ].join(' · ');
    void terminar() => Navigator.maybePop(context);
    if (!queda.alDia) {
      return MensajeCentrado(
        simbolo: '好',
        titulo: tr('Ronda terminada'),
        texto: '$hechas\n\n${tr('Quedan unos {0} min. Puedes seguir o volver más tarde.', [queda.minutos])}',
        acciones: [
          OutlinedButton(onPressed: terminar, child: Text(tr('Terminar'))),
          FilledButton(onPressed: () => _empezar(queda), child: Text(tr('Seguir'))),
        ],
      );
    }
    return MensajeCentrado(
      simbolo: '完',
      titulo: _huboRonda ? tr('Listo por hoy') : tr('Todo al día por hoy'),
      texto: [
        if (hechas.isNotEmpty) hechas,
        tr('Lo que viste hoy vuelve cuando estés por olvidarlo.'),
      ].join('\n\n'),
      acciones: [
        if (widget.despues case final despues?) ...[
          OutlinedButton(onPressed: terminar, child: Text(tr('Terminar'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(despues)),
        ] else ...[
          if (widget.plan == null)
            OutlinedButton(
              onPressed: () async => _empezar(await _repo.planDelDia(deMas: true)),
              child: Text(tr('Aprender algo más')),
            ),
          FilledButton(onPressed: terminar, child: Text(tr('Terminar'))),
        ],
      ],
    );
  }
}
