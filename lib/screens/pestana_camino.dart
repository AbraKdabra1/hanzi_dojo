// ─────────────────────────────────────────────────────────────────────────────
// pestana_camino.dart — 路 Camino: lo que toca hoy y la rama de unidades
//
// Arriba, lo que llevas de tu meta y tu racha. En medio, la rama: primero las
// seis lecciones de «Chino desde cero» y luego una flor por unidad (botón
// cerrado, el que toca con su anillo de avance, flor abierta y, si se te está
// olvidando, un pétalo caído). Después de HSK 6, los temas de HSK 7-9, para
// elegir. Se puede tocar cualquiera, y con el botón de la orilla se va de un
// nivel a otro. Abajo, al alcance del pulgar, «Continuar»: los repasos de hoy y
// después el paso que sigue.
//
// El dibujo está en painters/rama_camino.dart; qué unidad sigue, en
// datos/camino.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/desde_cero.dart';
import '../datos/modelos.dart';
import '../datos/repositorio_camino.dart';
import '../datos/repositorio_diario.dart';
import '../datos/repositorio_habito.dart';
import '../datos/repositorio_practica.dart';
import '../datos/sesion_diaria.dart';
import '../idioma.dart';
import '../painters/rama_camino.dart';
import '../tema.dart';
import '../widgets/boton_continuar.dart';
import '../widgets/fondo_tinta.dart';
import 'pantalla_desde_cero.dart';
import 'pantalla_examen.dart';
import 'pantalla_guiones.dart';
import 'pantalla_libro.dart';
import 'pantalla_paso.dart';
import 'pantalla_sesion.dart';
import 'pantalla_unidad.dart';

class PestanaCamino extends StatefulWidget {
  const PestanaCamino({super.key, this.visita = 0, required this.onProgreso});

  /// Cambia cada vez que se vuelve aquí: se recarga lo que toca.
  final int visita;

  /// Tocaste el resumen del día.
  final VoidCallback onProgreso;

  @override
  State<PestanaCamino> createState() => _PestanaCaminoState();
}

/// Todo lo que se ve, leído de una vez.
typedef _Datos = ({
  Camino camino,
  PlanDiario plan,
  RutaDesdeCero ruta,
  Set<int> lecciones,
  Map<int, int> simulacros,
  List<Guion> guiones,
  List<Libro> temas,
  int hoy,
  int meta,
  int racha,
  bool protegida,
});

class _PestanaCaminoState extends State<PestanaCamino> {
  _Datos? _datos;
  ScrollController? _scroll;

  /// El renglón que toca, para llevarlo a la vista cuando cambie.
  int? _enVista;

  /// A qué altura de la rama empieza cada renglón.
  double Function(int)? _altura;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  @override
  void didUpdateWidget(PestanaCamino antes) {
    super.didUpdateWidget(antes);
    if (antes.visita != widget.visita) _cargar();
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final repo = DatosApp.de(context);
    final racha = await repo.rachaConProtector();
    final protegidos = await repo.diasProtegidos();
    final ayer = DateUtils.dateOnly(DateTime.now().subtract(const Duration(days: 1)));
    final datos = (
      camino: await repo.camino(),
      plan: await repo.planDelDia(),
      ruta: await repo.rutaDesdeCero(),
      lecciones: await repo.leccionesTerminadas(),
      simulacros: await repo.mejoresSimulacros(),
      guiones: await repo.guiones(),
      temas: await repo.temas(),
      hoy: await repo.actividadHoy(),
      meta: await repo.metaDiaria(),
      racha: racha.actual,
      protegida: racha.actual > 0 && protegidos.any((d) => DateUtils.isSameDay(d, ayer)),
    );
    if (mounted) setState(() => _datos = datos);
  }

  Future<T?> _ir<T>(Widget pantalla) => Navigator.push<T>(context, MaterialPageRoute<T>(builder: (_) => pantalla));

  // ── Qué toca ─────────────────────────────────────────────────────────────

  /// La lección de «Chino desde cero» que toca, si las estás cursando.
  int? _leccion(_Datos d) => d.ruta.enCamino
      ? Iterable.generate(DesdeCeroRepositorio.totalLecciones).where((i) => !d.lecciones.contains(i)).firstOrNull
      : null;

  String _textoContinuar(_Datos d) {
    if (_leccion(d) case final i?) return tr('Chino desde cero, lección {0}', [i + 1]);
    final repasos = d.plan.repasos.length;
    final textoRepasos = repasos == 1 ? tr('1 repaso') : tr('{0} repasos', [repasos]);
    if (d.camino.actual case final u?) {
      if (repasos > 0) return tr('{0} y luego la unidad {1}', [textoRepasos, u.numero]);
      return tr('Unidad {0}: {1}', [u.numero, (u.siguiente ?? PasoUnidad.prueba).nombre]);
    }
    if (d.plan.alDia) return tr('Todo al día por hoy');
    final nuevos = d.plan.nuevos.length;
    return [
      if (repasos > 0) textoRepasos,
      if (nuevos > 0) nuevos == 1 ? tr('1 nuevo') : tr('{0} nuevos', [nuevos]),
      tr('unos {0} min', [d.plan.minutos]),
    ].join(' · ');
  }

  /// Queda algo de hoy: repasos, o el camino si aún no llegas a tu meta.
  bool _pendiente(_Datos d) =>
      _leccion(d) != null || !d.plan.alDia || (d.camino.actual != null && d.hoy < d.meta);

  Future<void> _continuar(_Datos d) async {
    if (_leccion(d) case final i?) {
      await _ir<void>(PantallaLeccion(indice: i));
      return;
    }
    final u = d.camino.actual;
    if (u == null || !d.plan.alDia) {
      final seguir = await _ir<bool>(PantallaSesion(
        despues: u == null ? null : tr('Unidad {0}', [u.numero]),
      ));
      if (u == null || seguir != true || !mounted) return;
    }
    await _ir<void>(PantallaPaso(unidad: u, paso: u.siguiente ?? PasoUnidad.prueba));
  }

  // ── En pantalla ──────────────────────────────────────────────────────────

  void _irA(int renglon) {
    final scroll = _scroll, altura = _altura;
    if (scroll == null || !scroll.hasClients || altura == null) return;
    // Un poco antes, para que no quede bajo la orilla desvanecida.
    scroll.jumpTo((altura(renglon) - 12).clamp(0.0, scroll.position.maxScrollExtent));
  }

  List<_Punto> _puntos(_Datos d) {
    final leccion = _leccion(d);
    final actual = leccion == null ? d.camino.actual : null;
    final lecciones = leccionesDesdeCero();
    return [
      _Punto.tramo(tr('Chino desde cero'), tr('{0} de {1}', [d.lecciones.length, lecciones.length])),
      for (final (i, l) in lecciones.indexed)
        _Punto(
          titulo: l.titulo,
          flor: d.lecciones.contains(i)
              ? EstadoFlor.abierta
              : (i == leccion ? EstadoFlor.boton : EstadoFlor.cerrada),
          toca: i == leccion,
          detalle: i == leccion ? tr('{0} min', [l.minutos]) : null,
          onTap: () => _ir<void>(PantallaLeccion(indice: i)),
        ),
      for (final nivel in d.camino.niveles) ...[
        _Punto.tramo(
          'HSK $nivel',
          tr('{0} de {1}', [d.camino.delNivel(nivel).where((u) => u.abierta).length, d.camino.delNivel(nivel).length]),
        ),
        for (final u in d.camino.delNivel(nivel))
          _Punto(
            titulo: '${u.numero}. ${u.titulo}',
            flor: u.olvidandose
                ? EstadoFlor.deshojada
                : u.abierta
                    ? EstadoFlor.abierta
                    : (u.id == actual?.id || u.aMedias ? EstadoFlor.boton : EstadoFlor.cerrada),
            toca: u.id == actual?.id,
            avance: u.abierta ? null : u.hechos / u.susPasos.length,
            detalle: u.olvidandose
                ? tr('Repásala')
                : (u.id == actual?.id || u.aMedias
                    ? tr('{0} de {1} pasos', [u.hechos, u.susPasos.length])
                    : null),
            onTap: () => _ir<void>(PantallaUnidad(unidad: u)),
          ),
        _Punto(
          titulo: tr('Simulacro HSK {0}', [nivel]),
          flor: (d.simulacros[nivel] ?? 0) >= 60 ? EstadoFlor.abierta : EstadoFlor.cerrada,
          detalle: d.simulacros[nivel] == null ? null : tr('Tu mejor: {0}', [d.simulacros[nivel]!]),
          onTap: () => _ir<void>(PantallaExamen.simulacro(nivel: nivel)),
        ),
        _Punto(
          titulo: tr('Practica con alguien'),
          flor: d.guiones.where((g) => g.nivel == nivel).every((g) => g.practicado)
              ? EstadoFlor.abierta
              : EstadoFlor.cerrada,
          detalle: 'HSK $nivel',
          onTap: () => _ir<void>(PantallaGuiones(nivel: nivel)),
        ),
      ],
      _Punto.tramo(
        tr('HSK 7-9, por temas'),
        tr('{0} de {1}', [d.temas.where((t) => t.terminado).length, d.temas.length]),
      ),
      for (final t in d.temas)
        _Punto(
          titulo: t.traducido,
          flor: t.terminado
              ? EstadoFlor.abierta
              : (t.capitulosLeidos > 0 ? EstadoFlor.boton : EstadoFlor.cerrada),
          avance: t.terminado ? null : t.avance,
          detalle: t.terminado || t.capitulosLeidos == 0
              ? null
              : tr('{0} de {1} textos', [t.capitulosLeidos, t.capitulos]),
          onTap: () => _ir<void>(PantallaLibro(libro: t)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _datos;
    final puntos = d == null ? const <_Punto>[] : _puntos(d);
    return FondoTintaChina(
      conRama: false, // aquí la rama es el camino
      child: SafeArea(
        bottom: false,
        child: d == null
            ? Center(child: CircularProgressIndicator(color: context.colores.icono))
            : Column(
                children: [
                  _ResumenDelDia(datos: d, onTap: widget.onProgreso),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _rama(puntos),
                        // La rama se desvanece arriba y abajo en vez de cortarse.
                        for (final arriba in [true, false]) _Orilla(arriba: arriba),
                        Align(
                          alignment: Alignment.topRight,
                          child: _OtroNivel(puntos: puntos, onIr: _irA),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: BotonContinuar(
                      titulo: tr('Continuar'),
                      detalle: _textoContinuar(d),
                      pendiente: _pendiente(d),
                      onTap: () => _continuar(d),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _rama(List<_Punto> puntos) => LayoutBuilder(builder: (context, espacio) {
        // La letra grande del teléfono necesita renglones más altos.
        final escala = MediaQuery.textScalerOf(context).scale(14) / 14;
        double alto(int i) => (puntos[i].esTramo ? 78 : 104) * math.max(1, escala * 0.86);

        double altura(int hasta) {
          var donde = 0.0;
          for (var i = 0; i < hasta; i++) {
            donde += alto(i);
          }
          return donde;
        }

        _altura = altura;
        final toca = puntos.indexWhere((p) => p.toca);
        final destino = math.max(0.0, altura(toca) - espacio.maxHeight * 0.36);
        final scroll = _scroll ??= ScrollController(initialScrollOffset: destino);
        if (_enVista != null && _enVista != toca && toca >= 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!scroll.hasClients) return;
            scroll.animateTo(math.min(destino, scroll.position.maxScrollExtent),
                duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
          });
        }
        _enVista = toca;
        return ListView.builder(
          controller: scroll,
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: puntos.length,
          itemExtentBuilder: (i, _) => i < puntos.length ? alto(i) : null,
          itemBuilder: (context, i) => _Renglon(
            punto: puntos[i],
            indice: i,
            total: puntos.length,
            hasta: toca < 0 ? puntos.length : toca,
          ),
        );
      });
}

/// Para no deslizar cientos de unidades: la lista de niveles, con lo que
/// llevas de cada uno.
class _OtroNivel extends StatelessWidget {
  const _OtroNivel({required this.puntos, required this.onIr});

  final List<_Punto> puntos;
  final ValueChanged<int> onIr;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return PopupMenuButton<int>(
      icon: Icon(Icons.unfold_more, color: c.suave),
      tooltip: tr('Ir a otro nivel'),
      onSelected: onIr,
      itemBuilder: (_) => [
        for (final (i, p) in puntos.indexed)
          if (p.esTramo)
            PopupMenuItem(
              value: i,
              child: Row(
                children: [
                  Expanded(child: Text(p.titulo, style: TextStyle(color: c.tinta))),
                  const SizedBox(width: 16),
                  Text(p.detalle!, style: TextStyle(fontSize: 13, color: c.suave)),
                ],
              ),
            ),
      ],
    );
  }
}

class _Orilla extends StatelessWidget {
  const _Orilla({required this.arriba});

  final bool arriba;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final papel = arriba ? c.papelArriba : c.papelAbajo;
    return Align(
      alignment: arriba ? Alignment.topCenter : Alignment.bottomCenter,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: arriba ? Alignment.topCenter : Alignment.bottomCenter,
              end: arriba ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [papel, papel.withValues(alpha: 0)],
            ),
          ),
          child: const SizedBox(height: 26, width: double.infinity),
        ),
      ),
    );
  }
}

/// Un renglón de la rama: el título de un tramo, una lección o una unidad.
class _Punto {
  const _Punto({
    required this.titulo,
    required this.flor,
    required VoidCallback this.onTap,
    this.toca = false,
    this.detalle,
    this.avance,
  }) : esTramo = false;

  const _Punto.tramo(this.titulo, String this.detalle)
      : esTramo = true,
        flor = EstadoFlor.ninguna,
        toca = false,
        avance = null,
        onTap = null;

  final bool esTramo;
  final String titulo;
  final String? detalle;
  final EstadoFlor flor;

  /// Es lo que sigue.
  final bool toca;

  /// De 0 a 1, si es una unidad sin terminar.
  final double? avance;
  final VoidCallback? onTap;
}

class _Renglon extends StatelessWidget {
  const _Renglon({required this.punto, required this.indice, required this.total, required this.hasta});

  final _Punto punto;
  final int indice, total, hasta;

  /// Entre la flor y su nombre.
  static const _aire = 42.0;

  /// Entre la rama y el título de un tramo.
  static const _aireTramo = 22.0;

  /// Dónde empieza el espacio del nombre. Un título de tramo no tiene flor
  /// que lo separe de la rama, que ahí pasa en diagonal: se cuenta desde lo
  /// más que se acerca a todo su alto, no solo al centro.
  double _orilla(double ancho, bool aLaDerecha) {
    final centro = ramaX(indice.toDouble()) * ancho;
    if (!punto.esTramo) return aLaDerecha ? centro + _aire : centro - _aire;
    final cerca = [for (final d in const [-0.35, -0.2, 0.0, 0.2, 0.35]) ramaX(indice + d) * ancho];
    return aLaDerecha ? cerca.reduce(math.max) + _aireTramo : cerca.reduce(math.min) - _aireTramo;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = punto;
    final pendiente = indice > hasta;
    return LayoutBuilder(builder: (context, espacio) {
      final x = ramaX(indice.toDouble()) * espacio.maxWidth;
      final aLaDerecha = x < espacio.maxWidth / 2; // el nombre, del lado con más lugar
      final alinea = aLaDerecha ? TextAlign.start : TextAlign.end;
      final orilla = _orilla(espacio.maxWidth, aLaDerecha);
      final conAnillo = p.toca || (p.flor == EstadoFlor.boton && (p.avance ?? 0) > 0);
      final contenido = CustomPaint(
        painter: PintorRamaCamino(
          indice: indice,
          total: total,
          hasta: hasta,
          flor: p.flor,
          nocturno: c.oscuro,
          anillo: conAnillo ? (p.toca ? c.acento : c.suave) : null,
          fondoAnillo: c.separador,
          avance: p.avance ?? 0,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: aLaDerecha ? orilla : 16,
            right: aLaDerecha ? 16 : espacio.maxWidth - orilla,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                p.titulo,
                textAlign: alinea,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: p.esTramo ? 19 : (p.toca ? 17 : 15),
                  height: 1.25,
                  fontWeight: p.esTramo || p.toca ? FontWeight.w700 : FontWeight.w500,
                  color: pendiente && !p.esTramo ? c.suave : c.tinta,
                ),
              ),
              if (p.detalle case final detalle?)
                Text(detalle,
                    textAlign: alinea,
                    maxLines: p.esTramo ? 1 : null, // su renglón es más bajo
                    overflow: p.esTramo ? TextOverflow.ellipsis : null,
                    style: TextStyle(fontSize: 13, color: c.suave)),
            ],
          ),
        ),
      );
      if (p.onTap == null) return Semantics(header: true, child: contenido);
      return Semantics(
        button: true,
        value: switch (p.flor) {
          EstadoFlor.abierta => tr('Terminada'),
          EstadoFlor.deshojada => tr('Terminada, conviene repasarla'),
          _ => null,
        },
        child: InkWell(onTap: p.onTap, borderRadius: BorderRadius.circular(24), child: contenido),
      );
    });
  }
}

/// Lo que llevas hoy de tu meta (anillo) y tu racha. Al tocarlo, tu progreso.
class _ResumenDelDia extends StatelessWidget {
  const _ResumenDelDia({required this.datos, required this.onTap});

  final _Datos datos;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final (:hoy, :meta, :racha, :protegida) =
        (hoy: datos.hoy, meta: datos.meta, racha: datos.racha, protegida: datos.protegida);
    final cumplida = hoy >= meta;
    return Semantics(
      button: true,
      label: tr('Hoy llevas {0} de {1}. Racha de {2} días.', [hoy, meta, racha]),
      hint: tr('Mi progreso'),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(
            children: [
              const Text('梅字', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 24, letterSpacing: 4)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      cumplida ? tr('Meta de hoy cumplida') : tr('Hoy: {0} de {1}', [hoy, meta]),
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.tinta),
                    ),
                    if (racha > 0)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (protegida) ...[
                            Icon(Icons.shield_outlined, size: 13, color: c.suave),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(racha == 1 ? tr('Racha: 1 día') : tr('Racha: {0} días', [racha]),
                                textAlign: TextAlign.end, style: TextStyle(fontSize: 12.5, color: c.suave)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 38,
                height: 38,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: meta == 0 ? 1 : (hoy / meta).clamp(0.0, 1.0).toDouble(),
                      strokeWidth: 3.6,
                      strokeCap: StrokeCap.round,
                      backgroundColor: c.separador,
                      color: c.tinta,
                    ),
                    if (cumplida) Center(child: Icon(Icons.check_rounded, size: 20, color: c.tinta)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
