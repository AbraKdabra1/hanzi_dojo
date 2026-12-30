// El botón «1×»: elegir qué tan rápido hablan las voces.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/widgets/ajuste_voz.dart';
import 'package:hanzi_dojo/widgets/boton_reportar.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/comunes.dart';
import 'package:hanzi_dojo/widgets/velocidad_voz.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory carpeta;
  late BaseDatos base;
  late Repositorio repo;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Voz.desactivada = true;
  });

  setUp(() async {
    carpeta = await Directory.systemTemp.createTemp('hanzi_dojo_velocidad');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
    Voz.ritmo.value = 1;
  });

  tearDown(() async {
    Voz.ritmo.value = 1;
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  Future<void> mostrar(WidgetTester tester, Widget pantalla) async {
    // Un teléfono chico (360 × 640 dp): nada debe salirse.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async => null);
    await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
    await tester.pump();
  }

  /// Toca [que] y espera a que se guarde.
  Future<void> tocar(WidgetTester tester, Finder que) async {
    await tester.tap(que);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
  }

  testWidgets('desde la barra se elige, se ve en el botón y se queda guardada', (tester) async {
    await mostrar(
      tester,
      Scaffold(
        appBar: BarraSuperior(
          titulo: 'Palabras',
          subtitulo: 'Unidad 25 · Un título bastante largo para un teléfono chico',
          acciones: [const BotonVelocidad(), BotonReportar(donde: () => '')],
        ),
      ),
    );
    expect(tester.getSize(find.byType(BotonVelocidad)).width, greaterThanOrEqualTo(48));
    await tocar(tester, find.text('1×'));
    expect(find.text('Velocidad de la voz'), findsOneWidget);
    for (final v in ['0.6×', '0.8×', '1.25×', '1.5×']) {
      expect(find.text(v), findsOneWidget);
    }
    await tocar(tester, find.text('0.8×'));
    expect(Voz.velocidad, 0.8);
    expect(await tester.runAsync(repo.velocidadVoz), 0.8);

    await tester.tapAt(const Offset(180, 200)); // fuera de la hoja
    await tester.pumpAndSettle();
    expect(find.text('Velocidad de la voz'), findsNothing);
    expect(find.descendant(of: find.byType(BotonVelocidad), matching: find.text('0.8×')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('también en Ajustes › Voz', (tester) async {
    await mostrar(tester, const Scaffold(body: SingleChildScrollView(child: AjusteVoz())));
    await tester.ensureVisible(find.text('1.25×'));
    await tocar(tester, find.text('1.25×'));
    expect(Voz.velocidad, 1.25);
    expect(await tester.runAsync(repo.velocidadVoz), 1.25);
  });

  test('quien tenía «Voz lenta» la sigue oyendo despacio, hasta que elija otra', () async {
    expect(await repo.velocidadVoz(), 1);
    await base.guardarAjuste('voz_lenta', '1');
    expect(await repo.velocidadVoz(), 0.8);
    await repo.guardarVelocidadVoz(1);
    expect(await repo.velocidadVoz(), 1);
    await base.guardarAjuste('voz_velocidad', '7');
    expect(await repo.velocidadVoz(), 0.8, reason: 'un valor que no existe no cuenta');
  });

  test('慢 siempre es más lento que la velocidad elegida', () {
    for (final v in AjustesLectura.velocidades) {
      Voz.ritmo.value = v;
      expect(Voz.velocidadLenta, lessThan(v));
      expect(Voz.velocidadLenta, greaterThanOrEqualTo(0.5));
    }
  });
}
