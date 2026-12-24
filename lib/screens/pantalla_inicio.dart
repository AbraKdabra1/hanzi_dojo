// ─────────────────────────────────────────────────────────────────────────────
// pantalla_inicio.dart — Pantalla principal
//
// - Resumen del día: anillo con lo que llevas de tu meta diaria y tu racha
//   (con un escudo si el protector la salvó). Al tocarlo, «Mi progreso»
//   (pantalla_estadisticas.dart), y desde ahí los logros.
// - Al volver de estudiar: aplica el protector de racha si hace falta, avisa
//   si cumpliste la meta y muestra los logros nuevos (fase 6).
// - «Continuar», el único botón en el acento: lo que toca hoy, ya decidido y
//   mezclado (pantalla_sesion.dart). Dice cuánto es y cuánto tardarás.
// - Debajo, una lista de cristal (widgets/tarjeta_vidrio.dart, PanelCristal)
//   para cuando quieras otra cosa:
//     练 Practicar → escribir por nivel, tonos, escucha… (pantalla_practica.dart)
//     读 Leer      → por dónde ibas (pantalla_biblioteca.dart)
// - Ajustes, con un punto si hay una versión nueva.
// - La primera vez, tras el tutorial: «¿Nunca has estudiado chino?». Si
//   eliges empezar desde cero, «Continuar» te lleva a las lecciones y
//   Practicar y Leer tienen candado hasta terminar las seis (o
//   desbloquearlas ya); ver pantalla_desde_cero.dart y datos/desde_cero.dart.
// - Fondo: rama de ciruelo en flor que se mece con el viento y suelta pétalos
//   (ver fondo_tinta.dart y painters/rama_ciruelo.dart).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/desde_cero.dart';
import '../datos/modelos.dart';
import '../datos/repositorio_diario.dart';
import '../datos/repositorio_habito.dart';
import '../datos/sesion_diaria.dart';
import '../helpers/actualizaciones.dart';
import '../helpers/habito.dart';
import '../tema.dart';
import '../widgets/apoyo.dart';
import '../widgets/aviso_version.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/logro_dialogo.dart';
import '../widgets/simbolo.dart';
import '../widgets/tarjeta_vidrio.dart';
import 'pantalla_ajustes.dart';
import 'pantalla_bienvenida.dart';
import 'pantalla_biblioteca.dart';
import 'pantalla_desde_cero.dart';
import 'pantalla_estadisticas.dart';
import 'pantalla_practica.dart';
import 'pantalla_sesion.dart';
import '../idioma.dart';

class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key});

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  /// Lo que toca hoy (null = cargando).
  PlanDiario? _plan;

  /// Por dónde ibas leyendo (null = aún nada).
  (Libro, int)? _lectura;
  int _racha = 0;
  int _hoy = 0;
  int _metaDiaria = HabitoRepositorio.metaPorDefecto;

  /// La racha sigue gracias al protector (se ve un escudo).
  bool _protegida = false;

  /// El tutorial se revisa una sola vez por apertura de la app.
  bool _tutorialRevisado = false;

  /// La versión nueva también (helpers/actualizaciones.dart); si hay una,
  /// Ajustes lleva un punto y ahí se ofrece.
  bool _versionRevisada = false;
  VersionNueva? _versionNueva;

  /// «Chino desde cero»: qué elegiste (null = cargando) y qué terminaste.
  RutaDesdeCero? _ruta;
  Set<int> _lecciones = const {};

  bool get _bloqueado => _ruta?.bloquea ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarResumen());
  }

  Future<void> _cargarResumen() async {
    final repo = DatosApp.de(context);
    // La primera vez: el tutorial (se puede omitir) y luego la pregunta de
    // «Chino desde cero» (también se puede omitir). A quien venía de una
    // versión sin ella y aún no estudia mucho se le pregunta una vez.
    var primeraVez = false;
    if (!_tutorialRevisado) {
      _tutorialRevisado = true;
      if (!await repo.tutorialVisto() && mounted) {
        primeraVez = true;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const PantallaBienvenida()),
        );
        if (!mounted) return;
      }
      if (await repo.rutaDesdeCero() == RutaDesdeCero.sinElegir && mounted) {
        primeraVez = true;
        final empezar = await Navigator.push<bool>(
          context,
          MaterialPageRoute<bool>(fullscreenDialog: true, builder: (_) => const PantallaComenzarDesdeCero()),
        );
        if (!mounted) return;
        if (empezar != null) await repo.elegirDesdeCero(empezar);
        if (empezar == true && mounted) {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PantallaDesdeCero()));
          if (!mounted) return;
        }
      }
    }
    final cubiertos = await repo.aplicarProtector();
    final plan = await repo.planDelDia();
    final lectura = await repo.ultimaLectura();
    final hoy = await repo.actividadHoy();
    final metaDiaria = await repo.metaDiaria();
    final racha = await repo.rachaConProtector();
    final protegidos = await repo.diasProtegidos();
    final logros = await repo.revisarLogros();
    final celebrarMeta = hoy >= metaDiaria && !await repo.metaCelebradaHoy();
    // Por si terminaste la última lección por otro camino (un respaldo).
    final desbloqueado = await repo.desbloquearSiTerminaste();
    final ruta = await repo.rutaDesdeCero();
    final lecciones = await repo.leccionesTerminadas();
    if (celebrarMeta) await repo.marcarMetaCelebrada();
    Habito.actualizarWidget();
    if (!mounted) return;
    final ayer = DateTime.now().subtract(const Duration(days: 1));
    setState(() {
      _plan = plan;
      _lectura = lectura;
      _hoy = hoy;
      _metaDiaria = metaDiaria;
      _racha = racha.actual;
      _ruta = ruta;
      _lecciones = lecciones;
      _protegida = racha.actual > 0 &&
          protegidos.any((d) => d.year == ayer.year && d.month == ayer.month && d.day == ayer.day);
    });
    if (desbloqueado) {
      final estudiar = await festejarDesbloqueo(context);
      if (!mounted) return;
      if (estudiar) {
        _ir(const PantallaSesion()); // al volver se carga (y avisa) lo demás
        return;
      }
    }
    final aviso = ScaffoldMessenger.of(context);
    if (cubiertos.isNotEmpty) {
      aviso.showSnackBar(SnackBar(
        content: Text(cubiertos.length == 1
            ? tr('Tu protector de racha cubrió el día que no practicaste. Hay uno por semana.')
            : tr('Tus protectores de racha cubrieron {0} días.', [cubiertos.length])),
        duration: const Duration(seconds: 5),
      ));
    }
    if (celebrarMeta) {
      aviso.showSnackBar(SnackBar(content: Text(tr('¡Meta del día cumplida! {0} de {1}', [hoy, metaDiaria]))));
    }
    if (logros.isNotEmpty) {
      await mostrarLogrosNuevos(context, logros);
      // Una sola vez en la vida de la app (ver widgets/apoyo.dart).
      if (mounted) await Apoyo.sugerirTrasLogro(context, repo);
    }
    // Al final, para no encimarse con lo demás. Recién visto el tutorial (o
    // la pregunta de «Chino desde cero») no se pregunta nada más: eso queda
    // para la siguiente vez.
    if (!_versionRevisada && mounted) {
      _versionRevisada = true;
      await _revisarVersion(preguntar: !primeraVez);
    }
  }

  Future<void> _revisarVersion({required bool preguntar}) async {
    if (!Actualizaciones.disponible) return;
    final repo = DatosApp.de(context);
    var avisar = await repo.avisarVersiones();
    if (avisar == null) {
      if (!preguntar || !mounted) return;
      avisar = await preguntarAvisoVersiones(context);
      if (avisar == null) return; // se cerró sin elegir: se pregunta otro día
      await repo.guardarAvisarVersiones(avisar);
    }
    if (!avisar) return;
    final resultado = await Actualizaciones.revisar(repo);
    final nueva = resultado.nueva;
    if (nueva == null || nueva.version == await repo.versionDescartada() || !mounted) return;
    setState(() => _versionNueva = nueva);
  }

  /// Ajustes ofrece la versión nueva; si ahí tocaste «Ahora no», se quita el
  /// punto.
  Future<void> _irAjustes() async {
    final repo = DatosApp.de(context);
    await _ir(PantallaAjustes(versionNueva: _versionNueva));
    final descartada = await repo.versionDescartada();
    if (mounted && _versionNueva?.version == descartada) setState(() => _versionNueva = null);
  }

  Future<void> _ir(Widget pantalla) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));
    _cargarResumen(); // al volver, actualizar el resumen del día
  }

  /// Leer o Practicar: con candado mientras cursas «Chino desde cero» se
  /// explica por qué y se ofrece seguir (o desbloquear ya).
  void _abrir(Widget pantalla) {
    if (_bloqueado) {
      _mostrarCandado();
    } else {
      _ir(pantalla);
    }
  }

  Future<void> _mostrarCandado() async {
    final c = context.colores;
    final total = DesdeCeroRepositorio.totalLecciones;
    final faltan = total - _lecciones.length;
    final eleccion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (contexto) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.lock_outline_rounded, size: 34, color: c.tinta),
              const SizedBox(height: 10),
              Text(
                tr('Primero, «Chino desde cero»'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                faltan == 1
                    ? tr('Te falta 1 lección (unos {0} minutos). Al terminarla se abre todo lo demás.',
                        [minutosDesdeCero(_lecciones)])
                    : tr('Te faltan {0} de {1} lecciones (unos {2} minutos). Al terminarlas se abre todo lo demás.',
                        [faltan, total, minutosDesdeCero(_lecciones)]),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: c.suave, height: 1.4),
              ),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.boton,
                  foregroundColor: c.textoBoton,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                onPressed: () => Navigator.pop(contexto, 'seguir'),
                child: Text(tr('Seguir con las lecciones')),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(contexto, 'desbloquear'),
                child: Text(tr('Ya sé lo básico: desbloquear todo'), style: TextStyle(color: c.suave)),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (eleccion) {
      case 'seguir':
        await _ir(const PantallaDesdeCero());
      case 'desbloquear':
        await DatosApp.de(context).elegirDesdeCero(false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Listo: todo desbloqueado. Las lecciones quedan al final de Ajustes.')),
        ));
        await _cargarResumen();
    }
  }

  /// «12 repasos · 5 nuevos · unos 8 min» (o «Todo al día»).
  String get _textoContinuar {
    if (_enLecciones) {
      return tr('Chino desde cero · {0} de {1}', [_lecciones.length, DesdeCeroRepositorio.totalLecciones]);
    }
    final plan = _plan ?? PlanDiario.vacio;
    if (plan.alDia) return tr('Todo al día por hoy');
    final repasos = plan.repasos.length, nuevos = plan.nuevos.length;
    return [
      if (repasos > 0) repasos == 1 ? tr('1 repaso') : tr('{0} repasos', [repasos]),
      if (nuevos > 0) nuevos == 1 ? tr('1 nuevo') : tr('{0} nuevos', [nuevos]),
      tr('unos {0} min', [plan.minutos]),
    ].join(' · ');
  }

  /// Aún cursas «Chino desde cero»: es lo que toca.
  bool get _enLecciones => _ruta?.enInicio ?? false;

  String get _textoLeer {
    final lectura = _lectura;
    if (lectura == null) return tr('Cuentos y leyendas con audio');
    final (libro, capitulo) = lectura;
    if (libro.capitulosLeidos >= libro.capitulos) return tr('Terminaste {0}: elige otro', [libro.titulo]);
    return tr('{0} · capítulo {1}', [libro.titulo, math.min(capitulo + 1, libro.capitulos)]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final pista = _bloqueado ? tr('Se abre al terminar «Chino desde cero»') : null;
    // Queda algo por hacer hoy: el botón va en el acento. Al día, en tinta y
    // sin insistir; lo que sigue entonces es leer.
    final pendiente = _enLecciones || !(_plan?.alDia ?? true);
    // Con candado, cada renglón dice para qué sirve; al tocarlo se explica
    // cuánto falta.
    final filas = <Widget>[
      FilaLista(
        hanzi: '练',
        titulo: tr('Practicar'),
        detalle: tr('Escribir, tonos, escucha y más'),
        bloqueado: _bloqueado,
        pista: pista,
        onTap: () => _abrir(const PantallaPractica()),
      ),
      FilaLista(
        hanzi: '读',
        titulo: tr('Leer'),
        detalle: _bloqueado ? tr('Cuentos y leyendas con audio') : _textoLeer,
        sigue: _plan != null && !pendiente,
        bloqueado: _bloqueado,
        pista: pista,
        onTap: () => _abrir(const PantallaBiblioteca()),
      ),
    ];
    return FondoTintaChina(
      ramaAnimada: true,
      child: Scaffold(
        // En horizontal (o con letra muy grande) el contenido no cabe: se
        // vuelve desplazable; en vertical ocupa la pantalla y los Spacer lo
        // reparten como siempre.
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, restricciones) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: restricciones.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  icon: Badge(
                    isLabelVisible: _versionNueva != null,
                    smallSize: 9,
                    backgroundColor: c.acento,
                    child: Icon(Icons.settings_outlined, color: c.icono),
                  ),
                  tooltip: _versionNueva == null
                      ? tr('Ajustes y créditos')
                      : tr('Ajustes: hay una versión nueva'),
                  onPressed: _irAjustes,
                ),
              ),
              const Spacer(),
              const Text('梅字', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w400, letterSpacing: 8)),
              Text('Meizi Hanzi', style: TextStyle(fontSize: 13, color: c.tenue, letterSpacing: 2)),
              const SizedBox(height: 26),

              // El día y la lista, del mismo ancho (cristal: ver PanelCristal).
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      _ResumenDelDia(
                        cargado: _plan != null,
                        racha: _racha,
                        protegida: _protegida,
                        hoy: _hoy,
                        metaDiaria: _metaDiaria,
                        onTap: () => _ir(const PantallaEstadisticas()),
                      ),
                      const SizedBox(height: 14),
                      _BotonContinuar(
                        detalle: _plan == null ? '' : _textoContinuar,
                        pendiente: pendiente,
                        onTap: _plan == null
                            ? null
                            : () => _ir(_enLecciones ? const PantallaDesdeCero() : const PantallaSesion()),
                      ),
                      const SizedBox(height: 14),
                      PanelCristal(child: ListaFilas(filas: filas)),
                    ],
                  ),
                ),
              ),
              // Más aire abajo que arriba: la lista queda al alcance del
              // pulgar sin pegarse a la orilla.
              const Spacer(flex: 2),
              const SizedBox(height: 16),
            ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Continuar» y cuánto es. En el acento si hay algo pendiente.
class _BotonContinuar extends StatelessWidget {
  const _BotonContinuar({required this.detalle, required this.pendiente, required this.onTap});

  final String detalle;
  final bool pendiente;

  /// null mientras carga.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final texto = pendiente ? c.textoAcento : c.tinta;
    return Material(
      color: pendiente ? c.acento : c.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: pendiente ? BorderSide.none : BorderSide(color: c.bordeLienzo, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(tr('Continuar'),
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: texto)),
                      const SizedBox(height: 2),
                      Text(detalle, style: TextStyle(fontSize: 13.5, height: 1.3, color: texto)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(Icons.arrow_forward_rounded, color: texto),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo que llevas hoy de tu meta (anillo) y tu racha, en cristal. Al tocarlo,
/// «Mi progreso».
class _ResumenDelDia extends StatelessWidget {
  const _ResumenDelDia({
    required this.cargado,
    required this.onTap,
    this.racha = 0,
    this.protegida = false,
    this.hoy = 0,
    this.metaDiaria = 20,
  });

  final bool cargado;
  final VoidCallback onTap;

  /// Días seguidos estudiando (0 = no se muestra).
  final int racha;
  final bool protegida;

  /// Repasos y ejercicios de hoy, y la meta diaria.
  final int hoy;
  final int metaDiaria;

  @override
  Widget build(BuildContext context) {
    if (!cargado) return const SizedBox(height: 66);
    final c = context.colores;
    final cumplida = hoy >= metaDiaria;
    return Semantics(
      button: true,
      label: tr('Hoy llevas {0} de {1}. Racha de {2} días.', [hoy, metaDiaria, racha]),
      hint: tr('Mi progreso'),
      excludeSemantics: true,
      onTap: onTap,
      child: PanelCristal(
        radio: 20,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 14, 10),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: metaDiaria == 0 ? 1 : (hoy / metaDiaria).clamp(0.0, 1.0).toDouble(),
                        strokeWidth: 4,
                        strokeCap: StrokeCap.round,
                        backgroundColor: c.separador,
                        color: c.tinta,
                      ),
                      Center(
                        child: cumplida
                            ? Icon(Icons.check_rounded, size: 22, color: c.tinta)
                            : Text('$hoy', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.tinta)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cumplida ? tr('Meta de hoy cumplida') : tr('Hoy: {0} de {1}', [hoy, metaDiaria]),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.tinta),
                      ),
                      if (racha > 0)
                        Row(
                          children: [
                            Flexible(
                              child: Text(racha == 1 ? tr('Racha: 1 día') : tr('Racha: {0} días', [racha]),
                                  style: TextStyle(fontSize: 13, color: c.suave)),
                            ),
                            if (protegida) ...[
                              const SizedBox(width: 5),
                              Icon(Icons.shield_outlined, size: 14, color: c.suave),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 24, color: c.tenue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
