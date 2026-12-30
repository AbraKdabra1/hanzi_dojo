// «Practica con alguien»: los guiones de cada nivel, que suenen, que cada papel
// vea solo lo suyo y que se recuerde cuáles ya se practicaron.
//   flutter test test/guiones_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/idioma.dart';
import 'package:hanzi_dojo/screens/pantalla_guiones.dart';
import 'package:hanzi_dojo/screens/pestana_camino.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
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
    carpeta = await Directory.systemTemp.createTemp('meizi_guiones');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
  });

  tearDown(() async {
    Idioma.actual.value = Lengua.espanol;
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  test('dos por nivel del camino, con dos papeles completos, en los dos idiomas', () async {
    final niveles = (await repo.camino()).niveles;
    expect(niveles.last, PantallaGuiones.ultimoNivel);
    final textos = <Lengua, Set<String>>{};
    for (final lengua in [Lengua.espanol, Lengua.ingles]) {
      Idioma.actual.value = lengua;
      for (final nivel in niveles) {
        final guiones = await repo.guiones(nivel);
        expect(guiones, hasLength(2), reason: 'HSK $nivel');
        for (final g in guiones) {
          expect(g.papeles, hasLength(2), reason: g.titulo);
          for (final p in g.papeles) {
            expect([p.metas.length, p.frases.length], [3, 4], reason: '${g.titulo}: ${p.quien}');
            (textos[lengua] ??= {}).addAll([g.titulo, g.escena, p.quien, ...p.metas]);
          }
        }
      }
    }
    expect(textos[Lengua.espanol]!.intersection(textos[Lengua.ingles]!), isEmpty);
  });

  test('sus frases suenan con las grabaciones', () async {
    final silabas = File('assets/audio/silabas.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
    final palabras = File('assets/audio/palabras.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
    final lecturas = Audio.leerLecturas(File('assets/audio/lecturas.txt').readAsStringSync());
    final faltan = <String>[];
    for (final g in await repo.guiones()) {
      for (final f in [for (final p in g.papeles) ...p.frases]) {
        expect(f.silabas.length, f.chino.runes.length, reason: f.chino);
        final plan = Audio.planDeLectura(f.chino,
            pinyin: f.silabas, palabras: palabras, silabas: silabas, lecturas: lecturas);
        // La r de 这儿 no está grabada: suena 这.
        if (plan.caracteres - plan.cubiertos > '儿'.allMatches(f.chino).length) faltan.add(f.chino);
      }
    }
    expect(faltan, isEmpty);
  });

  test('se recuerda cuáles practicaste', () async {
    final [a, b] = await repo.guiones(2);
    expect([a.practicado, b.practicado], [false, false]);
    await repo.marcarGuion(b.id);
    await repo.marcarGuion(b.id);
    await repo.marcarGuion((await repo.guiones(1)).first.id);
    expect([for (final g in await repo.guiones()) if (g.practicado) (g.nivel, g.id)], [(1, 11), (2, 22)]);
  });

  group('En pantalla', () {
    /// Deja que se lean los datos. Con [hasta], sigue esperando a que se cumpla:
    /// en una computadora ocupada, leer y guardar tarda más.
    Future<void> esperar(WidgetTester tester, {int veces = 8, bool Function()? hasta}) async {
      for (var i = 0; i < veces || (i < 200 && hasta != null && !hasta()); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> abrir(WidgetTester tester, Widget pantalla) async {
      // Un teléfono chico y con letra grande: nada debe salirse.
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
      await esperar(tester);
    }

    testWidgets('cada papel ve solo lo suyo; al terminar queda marcado', (tester) async {
      final guion = (await tester.runAsync(() => repo.guiones(3)))!.first;
      final [uno, otro] = guion.papeles;
      await abrir(tester, const PantallaGuiones(nivel: 3));
      await tester.tap(find.text(guion.titulo));
      await esperar(tester);
      for (final m in [...uno.metas, ...otro.metas]) {
        expect(find.text(m), findsNothing); // nadie ha elegido
      }
      await tester.tap(find.text(uno.quien));
      await esperar(tester, veces: 2);
      expect(find.text(uno.metas.first), findsOneWidget);
      expect(find.text(otro.metas.first), findsNothing);
      await tester.tap(find.text(otro.quien));
      await esperar(tester, veces: 2);
      expect(find.text(uno.metas.first), findsNothing);
      expect(find.text(otro.metas.first), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ya lo practicamos'), 250, scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(find.text('Ya lo practicamos'));
      await tester.pump();
      await tester.tap(find.text('Ya lo practicamos'));
      await esperar(tester,
          hasta: () =>
              find.byType(PantallaGuion).evaluate().isEmpty && find.byIcon(Icons.check_rounded).evaluate().isNotEmpty);
      expect(find.byType(PantallaGuion), findsNothing);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('en el camino están al terminar cada nivel', (tester) async {
      await abrir(tester, Scaffold(body: PestanaCamino(onProgreso: () {})));
      await esperar(tester, hasta: () => find.byTooltip('Ir a otro nivel').evaluate().isNotEmpty);
      await tester.tap(find.byTooltip('Ir a otro nivel'));
      await esperar(tester, veces: 4);
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, 'HSK 2'));
      await esperar(tester, veces: 4);
      // Justo antes de HSK 2, el final de HSK 1.
      await tester.drag(find.byType(ListView).first, const Offset(0, 130));
      await esperar(tester, veces: 4);
      await tester.tap(find.text('Practica con alguien'));
      await esperar(tester);
      expect(tester.widget<PantallaGuiones>(find.byType(PantallaGuiones)).nivel, 1);
    });
  });
}
