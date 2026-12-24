// El inicio: «Continuar» dice cuánto toca hoy y lleva a la sesión; la lista de
// cristal, cada renglón a su pantalla; el resumen del día lleva a «Mi progreso» y el engrane avisa si
// hay una versión nueva. (La pregunta de «Chino desde cero» y los candados están en
// desde_cero_test.dart.)
//   flutter test test/inicio_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/desde_cero.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_diario.dart';
import 'package:hanzi_dojo/datos/repositorio_frases.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/actualizaciones.dart';
import 'package:hanzi_dojo/helpers/energia.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/screens/pantalla_ajustes.dart';
import 'package:hanzi_dojo/screens/pantalla_biblioteca.dart';
import 'package:hanzi_dojo/screens/pantalla_estadisticas.dart';
import 'package:hanzi_dojo/screens/pantalla_desde_cero.dart';
import 'package:hanzi_dojo/screens/pantalla_inicio.dart';
import 'package:hanzi_dojo/screens/pantalla_sesion.dart';
import 'package:hanzi_dojo/widgets/aviso_version.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/simbolo.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    Energia.ahorro.value = false;
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  Future<void> esperar(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> mostrarInicio(WidgetTester tester) async {
    // Un teléfono chico (360 × 640 dp): nada debe salirse.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async => null);
    await tester.pumpWidget(DatosApp(repo: repo, child: const MaterialApp(home: PantallaInicio())));
    await esperar(tester);
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox()); // apaga los relojes del inicio
    await tester.pump(const Duration(seconds: 5));
  }

  /// Los renglones marcados con el acento.
  List<String> marcados(WidgetTester tester) =>
      [for (final f in tester.widgetList<FilaLista>(find.byType(FilaLista))) if (f.sigue) f.titulo];

  testWidgets('«Continuar» dice cuánto toca y abre la sesión; Leer, por dónde ibas', (tester) async {
    final (libro, plan) = (await tester.runAsync(() async {
      final libro = (await repo.libros()).firstWhere((l) => l.capitulos > 1);
      await base.db.insert('lectura', {'libro': libro.clave, 'capitulo': 1, 'momento': 1790000000});
      return (libro, await repo.planDelDia());
    }))!;
    await mostrarInicio(tester);

    expect(find.text('Continuar'), findsOneWidget);
    // Aún sin repasos pendientes.
    expect(find.text('${plan.nuevos.length} nuevos · unos ${plan.minutos} min'), findsOneWidget);
    expect(find.text('Escribir, tonos, escucha y más'), findsOneWidget);
    expect(find.text('${libro.titulo} · capítulo 2'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(3)); // con el resumen del día
    expect(marcados(tester), isEmpty); // el acento es de «Continuar»
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
    expect(find.text('Chino desde cero'), findsNothing); // lo omitió: está en Ajustes
    // Cristal de verdad: el fondo se desenfoca detrás del resumen y la lista.
    expect(find.byType(BackdropFilter), findsNWidgets(2));

    await tester.tap(find.text('Leer'));
    await esperar(tester);
    expect(find.byType(PantallaBiblioteca), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await esperar(tester);
    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    expect(find.byType(PantallaSesion), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('con todo al día, lo que sigue es leer', (tester) async {
    await tester.runAsync(() async {
      await repo.guardarLimiteNuevosPorDia(0);
      await repo.guardarLimitePalabrasPorDia(0);
      // Las frases de hoy ya las viste.
      final plan = await repo.planDelDia();
      for (final e in plan.nuevos) {
        await repo.registrarFrase((await repo.frase(e.id))!, Calificacion.medio);
      }
    });
    await mostrarInicio(tester);
    expect(find.text('Todo al día por hoy'), findsOneWidget);
    expect(marcados(tester), ['Leer']);
    await cerrar(tester);
  });

  testWidgets('el resumen del día lleva a Mi progreso', (tester) async {
    await mostrarInicio(tester);
    await tester.tap(find.textContaining('Hoy: 0 de'));
    await esperar(tester);
    expect(find.byType(PantallaEstadisticas), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('una versión nueva: un punto en el engrane y el aviso en Ajustes', (tester) async {
    final antes = Actualizaciones.consultar;
    addTearDown(() => Actualizaciones.consultar = antes);
    Actualizaciones.consultar = (_) async => '[{"tag_name": "v9.0.0", "assets": []}]';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'),
        (llamada) async => {'version': '2.1.0', 'compilacion': '1', 'modelo': 'Prueba', 'android': '14 (API 34)'});
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'), null));
    await tester.runAsync(() => repo.guardarAvisarVersiones(true));
    await mostrarInicio(tester);

    final engrane = find.byTooltip('Ajustes: hay una versión nueva');
    expect(engrane, findsOneWidget);
    expect(find.byType(TarjetaVersionNueva), findsNothing); // en el inicio no estorba
    await tester.tap(engrane);
    await esperar(tester);
    expect(find.byType(PantallaAjustes), findsOneWidget);
    expect(find.byType(TarjetaVersionNueva), findsOneWidget);

    // «Ahora no»: se quita de Ajustes y, al volver, el punto también.
    await tester.tap(find.text('Ahora no'));
    await esperar(tester);
    expect(find.byType(TarjetaVersionNueva), findsNothing);
    expect(await tester.runAsync(repo.versionDescartada), '9.0.0');
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await esperar(tester);
    expect(find.byTooltip('Ajustes y créditos'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('con el ahorro de batería, el cristal no desenfoca', (tester) async {
    Energia.ahorro.value = true;
    await mostrarInicio(tester);
    expect(find.text('Continuar'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    await cerrar(tester);
  });

  testWidgets('desde cero: «Continuar» son las lecciones', (tester) async {
    await tester.runAsync(() async {
      await repo.elegirDesdeCero(true);
      await repo.terminarLeccion(0);
      await repo.terminarLeccion(1);
    });
    await mostrarInicio(tester);
    expect(find.text('Chino desde cero · 2 de 6'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(2));
    expect(marcados(tester), isEmpty);
    expect(find.textContaining('nuevos'), findsNothing);
    await tester.tap(find.text('Continuar'));
    await esperar(tester);
    expect(find.byType(PantallaDesdeCero), findsOneWidget);
    await cerrar(tester);
  });
}
