// ─────────────────────────────────────────────────────────────────────────────
// pantalla_inicio.dart — Las cuatro pestañas de la app
//
//   路 Camino   lo que toca hoy y la rama de unidades (pestana_camino.dart)
//   习 Repasar  los repasos de hoy y la práctica libre (pantalla_practica.dart)
//   读 Leer     los libros por nivel y los tuyos (pantalla_biblioteca.dart)
//   我 Yo       tu avance, tus logros y los ajustes (pantalla_estadisticas.dart)
//
// Además, lo que pasa una vez al abrir la app o al volver a ella desde
// cualquier pantalla:
//   · La primera vez, el tutorial y «¿Nunca has estudiado chino?».
//   · El protector de racha, si hizo falta; el aviso de la meta cumplida y los
//     logros nuevos.
//   · Si hay una versión nueva, un punto en «Yo» (se ofrece en Ajustes).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/desde_cero.dart';
import '../datos/repositorio_camino.dart';
import '../datos/repositorio_habito.dart';
import '../helpers/actualizaciones.dart';
import '../helpers/habito.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/apoyo.dart';
import '../widgets/aviso_version.dart';
import '../widgets/logro_dialogo.dart';
import 'pantalla_ajustes.dart';
import 'pantalla_biblioteca.dart';
import 'pantalla_bienvenida.dart';
import 'pantalla_desde_cero.dart';
import 'pantalla_estadisticas.dart';
import 'pantalla_paso.dart';
import 'pantalla_practica.dart';
import 'pestana_camino.dart';

class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key});

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  static const _camino = 0, _repasar = 1, _leer = 2, _yo = 3;

  int _pestana = _camino;

  /// Cuántas veces se ha mostrado cada pestaña: 0 = aún no se construye; cada
  /// vez que cambia, se recarga.
  final _visitas = [1, 0, 0, 0];

  /// Nada tapa el inicio (ni otra pantalla ni un diálogo).
  bool _aLaVista = false;
  bool _refrescando = false;

  /// El tutorial y la versión nueva se revisan una sola vez por apertura.
  bool _tutorialRevisado = false;
  bool _versionRevisada = false;
  VersionNueva? _versionNueva;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final aLaVista = ModalRoute.isCurrentOf(context) ?? true;
    if (aLaVista && !_aLaVista) WidgetsBinding.instance.addPostFrameCallback((_) => _refrescar());
    _aLaVista = aLaVista;
  }

  void _irA(int pestana) => setState(() {
        _pestana = pestana;
        _visitas[pestana]++;
      });

  /// Al abrir la app y cada vez que se vuelve de otra pantalla.
  Future<void> _refrescar() async {
    if (_refrescando || !mounted) return;
    _refrescando = true;
    try {
      await _novedades();
    } finally {
      _refrescando = false;
    }
  }

  Future<void> _novedades() async {
    final repo = DatosApp.de(context);
    final primeraVez = await _bienvenida();
    if (!mounted) return;
    final cubiertos = await repo.aplicarProtector();
    final hoy = await repo.actividadHoy();
    final metaDiaria = await repo.metaDiaria();
    final logros = await repo.revisarLogros();
    final celebrarMeta = hoy >= metaDiaria && !await repo.metaCelebradaHoy();
    if (celebrarMeta) await repo.marcarMetaCelebrada();
    final terminoDesdeCero = await repo.cerrarDesdeCero();
    Habito.actualizarWidget();
    if (!mounted) return;
    setState(() => _visitas[_pestana]++);

    if (terminoDesdeCero) {
      final seguir = await festejarDesdeCero(context);
      final unidad = seguir ? await repo.unidadActual() : null;
      if (!mounted) return;
      if (unidad != null) {
        // Al volver se avisa lo demás.
        Navigator.push(
          context,
          MaterialPageRoute<void>(
              builder: (_) => PantallaPaso(unidad: unidad, paso: unidad.siguiente ?? PasoUnidad.prueba)),
        );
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

  /// La primera vez: el tutorial (se puede omitir) y luego la pregunta de
  /// «Chino desde cero» (también se puede omitir). A quien venía de una
  /// versión sin ella y aún no estudia mucho se le pregunta una vez. true si
  /// se mostró algo.
  Future<bool> _bienvenida() async {
    if (_tutorialRevisado) return false;
    _tutorialRevisado = true;
    final repo = DatosApp.de(context);
    Future<T?> mostrar<T>(Widget pantalla) =>
        Navigator.push<T>(context, MaterialPageRoute<T>(fullscreenDialog: true, builder: (_) => pantalla));

    var algo = false;
    if (!await repo.tutorialVisto() && mounted) {
      algo = true;
      await mostrar<void>(const PantallaBienvenida());
    }
    if (mounted && await repo.rutaDesdeCero() == RutaDesdeCero.sinElegir && mounted) {
      algo = true;
      final empezar = await mostrar<bool>(const PantallaComenzarDesdeCero());
      if (empezar != null) await repo.elegirDesdeCero(empezar);
    }
    return algo;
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
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => PantallaAjustes(versionNueva: _versionNueva)));
    final descartada = await repo.versionDescartada();
    if (mounted && _versionNueva?.version == descartada) setState(() => _versionNueva = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    Widget pestana(int i, Widget Function() construir) => _visitas[i] == 0 ? const SizedBox() : construir();

    NavigationDestination destino(String hanzi, String nombre, {bool punto = false}) {
      Widget icono(Color color, FontWeight peso) => Badge(
            isLabelVisible: punto,
            smallSize: 8,
            backgroundColor: c.acento,
            child: ExcludeSemantics(
              child: Text(hanzi,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontSize: 22, height: 1.15, color: color, fontWeight: peso)),
            ),
          );
      return NavigationDestination(
        icon: icono(c.suave, FontWeight.w400),
        selectedIcon: icono(c.tinta, FontWeight.w700),
        label: nombre,
        tooltip: punto ? tr('{0}: hay una versión nueva', [nombre]) : nombre,
      );
    }

    return PopScope(
      // Atrás, desde otra pestaña, regresa al camino; ahí sí sale de la app.
      canPop: _pestana == _camino,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _irA(_camino);
      },
      child: Scaffold(
        backgroundColor: c.papelAbajo,
        body: IndexedStack(
          index: _pestana,
          sizing: StackFit.expand,
          children: [
            PestanaCamino(visita: _visitas[_camino], onProgreso: () => _irA(_yo)),
            pestana(_repasar, () => PantallaPractica(visita: _visitas[_repasar])),
            pestana(_leer, () => PantallaBiblioteca(visita: _visitas[_leer])),
            pestana(
              _yo,
              () => PantallaEstadisticas(
                visita: _visitas[_yo],
                onAjustes: _irAjustes,
                hayVersionNueva: _versionNueva != null,
              ),
            ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.separador))),
          child: NavigationBar(
            height: 66,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            indicatorColor: c.separador,
            labelTextStyle: WidgetStateProperty.resolveWith((estados) => TextStyle(
                  fontSize: 12.5,
                  fontWeight: estados.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
                  color: estados.contains(WidgetState.selected) ? c.tinta : c.suave,
                )),
            selectedIndex: _pestana,
            onDestinationSelected: _irA,
            destinations: [
              destino('路', tr('Camino')),
              destino('习', tr('Repasar')),
              destino('读', tr('Leer')),
              destino('我', tr('Yo'), punto: _versionNueva != null),
            ],
          ),
        ),
      ),
    );
  }
}
