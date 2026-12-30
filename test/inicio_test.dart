// El inicio: las cuatro pestañas, qué dice y qué abre «Continuar» (lecciones,
// repasos, el paso de la unidad que toca), la rama, y el punto de «Yo» cuando
// hay una versión nueva. (La pregunta de «Chino desde cero», en
// desde_cero_test.dart; los pasos de una unidad, en camino_test.dart.)
//   flutter test test/inicio_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/desde_cero.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
import 'package:hanzi_dojo/datos/repositorio_diario.dart';
import 'package:hanzi_dojo/datos/repositorio_frases.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/actualizaciones.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/screens/pantalla_ajustes.dart';
import 'package:hanzi_dojo/screens/pantalla_biblioteca.dart';
import 'package:hanzi_dojo/screens/pantalla_desde_cero.dart';
import 'package:hanzi_dojo/screens/pantalla_estadisticas.dart';
import 'package:hanzi_dojo/screens/pantalla_inicio.dart';
import 'package:hanzi_dojo/screens/pantalla_paso.dart';
import 'package:hanzi_dojo/screens/pantalla_practica.dart';
import 'package:hanzi_dojo/screens/pantalla_sesion.dart';
import 'package:hanzi_dojo/screens/pantalla_unidad.dart';
import 'package:hanzi_dojo/screens/pestana_camino.dart';
import 'package:hanzi_dojo/widgets/aviso_version.dart';
import 'package:hanzi_dojo/widgets/boton_continuar.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ayudas.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

void main() {
  late Directory carpeta;
  late BaseDatos base;
  late Repositorio repo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Voz.desactivada = true;
    Sensaciones.desactivadas = true;
  });

  setUp(() async {
    carpeta = await Directory.systemTemp.createTemp('meizi_inicio');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
    // Sin tutorial ni preguntas encima: directo al inicio.
    await repo.marcarTutorialVisto();
    await repo.elegirDesdeCero(false);
    await repo.guardarAvisarVersiones(false);
  });

  tearDown(() async {
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  /// Con [hasta], sigue esperando a que se cumpla: en una computadora ocupada,
  /// las consultas tardan más.
  Future<void> esperar(WidgetTester tester, {bool Function()? hasta}) async {
    for (var i = 0; i < 14 || (i < 200 && hasta != null && !hasta()); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> mostrarInicio(WidgetTester tester, {double letra = 1}) async {
    // Un teléfono chico (360 × 640 dp): nada debe salirse.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = letra;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async => null);
    await tester.pumpWidget(DatosApp(repo: repo, child: const MaterialApp(home: PantallaInicio())));
    await esperar(tester,
        hasta: () =>
            find.byType(BotonContinuar).evaluate().isNotEmpty && find.byTooltip('Ir a otro nivel').evaluate().isNotEmpty);
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<void> pestana(WidgetTester tester, String nombre) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(nombre)));
    await esperar(tester);
  }

  void volver(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first).pop();

  BotonContinuar continuar(WidgetTester tester) => tester.widget(find.byType(BotonContinuar));

  testWidgets('la primera vez, «Continuar» es el primer paso de la unidad 1', (tester) async {
    await mostrarInicio(tester);
    expect(continuar(tester).detalle, 'Unidad 1: Oír');
    expect(continuar(tester).pendiente, isTrue);
    // Más arriba, el primer tramo: las lecciones, sin candado.
    await tester.drag(find.byType(ListView).first, const Offset(0, 1500));
    await esperar(tester);
    expect(find.text('Chino desde cero'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    final paso = tester.widget<PantallaPaso>(find.byType(PantallaPaso));
    expect((paso.unidad.id, paso.paso), (101, PasoUnidad.oir));
    await cerrar(tester);
  });

  testWidgets('la lista de niveles lleva a cualquiera de la rama', (tester) async {
    await mostrarInicio(tester, letra: 1.3);
    final niveles = (await tester.runAsync(repo.camino))!.niveles;
    for (final n in [niveles.last, niveles.first]) {
      await tester.tap(find.byTooltip('Ir a otro nivel'));
      await esperar(tester);
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, 'HSK $n'));
      await esperar(tester);
      expect(find.text('HSK $n').hitTestable(), findsOneWidget);
      expect(find.textContaining('1. ').hitTestable(), findsWidgets);
    }
    await cerrar(tester);
  });

  testWidgets('las pestañas: cada una su pantalla, y atrás vuelve al camino', (tester) async {
    await mostrarInicio(tester);
    expect(find.byType(PantallaPractica), findsNothing); // no se arman hasta abrirlas
    await pestana(tester, 'Repasar');
    expect(find.byType(PantallaPractica), findsOneWidget);
    expect(find.text('Sin repasos por hoy'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    await pestana(tester, 'Leer');
    expect(find.byType(PantallaBiblioteca), findsOneWidget);
    await pestana(tester, 'Yo');
    expect(find.byType(PantallaEstadisticas), findsOneWidget);
    await tester.binding.handlePopRoute();
    await esperar(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
    // El resumen del día, arriba, lleva a tu progreso.
    await tester.tap(find.textContaining('Hoy: 0 de'));
    await esperar(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
    await cerrar(tester);
  });

  testWidgets('con repasos, primero los repasos y después la unidad', (tester) async {
    await tester.runAsync(() async {
      final p = (await repo.palabraPorTexto('朋友'))!;
      await repo.registrarPalabra(p, Calificacion.medio, ahora: DateTime.now().subtract(const Duration(days: 20)));
      await terminarCamino(base, hasta: 102);
    });
    await mostrarInicio(tester);
    expect(continuar(tester).detalle, '1 repaso y luego la unidad 3');
    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    expect(find.byType(PantallaSesion), findsOneWidget);
    await tester.tap(find.text('Mostrar'));
    await tester.pump();
    await tester.tap(find.text('Medio'));
    await esperar(tester);
    // Al terminar se ofrece seguir con la unidad.
    await tester.tap(find.widgetWithText(FilledButton, 'Unidad 3'));
    await esperar(tester);
    expect(tester.widget<PantallaPaso>(find.byType(PantallaPaso)).unidad.id, 103);
    volver(tester);
    await esperar(tester);
    expect(continuar(tester).detalle, 'Unidad 3: Oír');
    await cerrar(tester);
  });

  testWidgets('la rama: se lleva a la vista lo que toca y se abre cualquier unidad', (tester) async {
    await tester.runAsync(() => terminarCamino(base, hasta: 110));
    await mostrarInicio(tester);
    final camino = (await tester.runAsync(repo.camino))!;
    final u11 = camino.actual!;
    expect(u11.id, 111);
    expect(find.text('11. ${u11.titulo}'), findsOneWidget);
    expect(find.text('0 de 6 pasos'), findsOneWidget);
    // Una que aún no toca también se abre.
    await tester.tap(find.textContaining('12. '));
    await esperar(tester);
    expect(tester.widget<PantallaUnidad>(find.byType(PantallaUnidad)).unidad.id, 112);
    volver(tester);
    await esperar(tester);
    await cerrar(tester);
  });

  testWidgets('cabe con la letra del teléfono al doble', (tester) async {
    await mostrarInicio(tester, letra: 2);
    expect(find.text('Continuar'), findsOneWidget);
    // Todo el camino, de la primera lección a los temas.
    final camino = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    var tramos = 0;
    for (var y = 0.0; y < camino.maxScrollExtent; y += 450) {
      camino.jumpTo(y);
      await tester.pump();
      if (find.textContaining('HSK 7-9').evaluate().isNotEmpty) tramos++;
    }
    expect(tramos, greaterThan(0), reason: 'se llegó hasta el final');
    camino.jumpTo(0);
    await tester.pump();
    for (final p in ['Repasar', 'Leer', 'Yo']) {
      await pestana(tester, p);
    }
    await cerrar(tester);
  });

  testWidgets('terminado el camino, «Continuar» sigue con lo nuevo de tu nivel', (tester) async {
    final plan = (await tester.runAsync(() async {
      await terminarCamino(base);
      return repo.planDelDia();
    }))!;
    await mostrarInicio(tester);
    expect(continuar(tester).detalle, '${plan.nuevos.length} nuevos · unos ${plan.minutos} min');
    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    expect(find.byType(PantallaSesion), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('con todo al día, lo dice y suelta el acento', (tester) async {
    await tester.runAsync(() async {
      await terminarCamino(base);
      await repo.guardarLimiteNuevosPorDia(0);
      await repo.guardarLimitePalabrasPorDia(0);
      // Las frases de hoy ya las viste.
      final plan = await repo.planDelDia();
      for (final e in plan.nuevos) {
        await repo.registrarFrase((await repo.frase(e.id))!, Calificacion.medio);
      }
    });
    await mostrarInicio(tester);
    expect(continuar(tester).detalle, 'Todo al día por hoy');
    expect(continuar(tester).pendiente, isFalse);
    await cerrar(tester);
  });

  testWidgets('una versión nueva: un punto en «Yo» y el aviso en Ajustes', (tester) async {
    final antes = Actualizaciones.consultar;
    addTearDown(() => Actualizaciones.consultar = antes);
    Actualizaciones.consultar = (_) async => '[{"tag_name": "v9.0.0", "assets": []}]';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'),
        (llamada) async => {'version': '2.1.0', 'compilacion': '1', 'modelo': 'Prueba', 'android': '14 (API 34)'});
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'), null));
    await tester.runAsync(() => repo.guardarAvisarVersiones(true));
    await mostrarInicio(tester);
    await esperar(tester, hasta: () => find.byTooltip('Yo: hay una versión nueva').evaluate().isNotEmpty);

    expect(find.byTooltip('Yo: hay una versión nueva'), findsOneWidget);
    expect(find.byType(TarjetaVersionNueva), findsNothing); // en el inicio no estorba
    await pestana(tester, 'Yo');
    await tester.tap(find.byTooltip('Ajustes: hay una versión nueva'));
    await esperar(tester);
    expect(find.byType(PantallaAjustes), findsOneWidget);
    expect(find.byType(TarjetaVersionNueva), findsOneWidget);

    // «Ahora no»: se quita de Ajustes y, al volver, el punto también.
    await tester.tap(find.text('Ahora no'));
    await esperar(tester);
    expect(find.byType(TarjetaVersionNueva), findsNothing);
    expect(await tester.runAsync(repo.versionDescartada), '9.0.0');
    volver(tester);
    await esperar(tester);
    expect(find.byTooltip('Ajustes y créditos'), findsOneWidget);
    expect(find.byTooltip('Yo: hay una versión nueva'), findsNothing);
    await cerrar(tester);
  });

  testWidgets('«Buscar ahora» sube al aviso con su botón para actualizar', (tester) async {
    final antes = Actualizaciones.consultar;
    addTearDown(() => Actualizaciones.consultar = antes);
    Actualizaciones.consultar = (_) async => '[{"tag_name": "v9.0.0", "assets": [{"name": "Meizi_Hanzi_9.0.0_universal.apk", '
        '"browser_download_url": "https://github.com/x/Meizi_Hanzi_9.0.0_universal.apk", "size": 68000000, '
        '"digest": "sha256:${'0f' * 32}"}]}]';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('hanzi_dojo/archivos'),
        (llamada) async => {
              'version': '2.1.0',
              'compilacion': '1',
              'modelo': 'Prueba',
              'android': '14 (API 34)',
            });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'), null));
    await tester.runAsync(() => repo.guardarAvisarVersiones(false)); // aunque el aviso esté apagado
    await mostrarInicio(tester);
    await pestana(tester, 'Yo');
    await tester.tap(find.byTooltip('Ajustes y créditos'));
    await esperar(tester);
    expect(find.byType(TarjetaVersionNueva), findsNothing);
    await tester.scrollUntilVisible(find.text('Buscar ahora'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(find.text('Buscar ahora'));
    await esperar(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(TarjetaVersionNueva).hitTestable(), findsOneWidget);
    expect(find.text('Actualizar').hitTestable(), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('desde cero: «Continuar» es la lección que sigue', (tester) async {
    await tester.runAsync(() async {
      await repo.elegirDesdeCero(true);
      await repo.terminarLeccion(0);
      await repo.terminarLeccion(1);
    });
    await mostrarInicio(tester);
    expect(continuar(tester).detalle, 'Chino desde cero, lección 3');
    expect(find.byType(PestanaCamino), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    expect(tester.widget<PantallaLeccion>(find.byType(PantallaLeccion)).indice, 2);
    await cerrar(tester);
  });
}
