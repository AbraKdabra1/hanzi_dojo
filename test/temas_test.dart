// «HSK 7-9, por temas»: los 29 temas del temario, sus textos en los dos idiomas,
// que no se cuenten como libros, sus palabras para practicar y las pantallas.
//   flutter test test/temas_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/idioma.dart';
import 'package:hanzi_dojo/screens/pantalla_biblioteca.dart';
import 'package:hanzi_dojo/screens/pantalla_lectura.dart';
import 'package:hanzi_dojo/screens/pantalla_libro.dart';
import 'package:hanzi_dojo/screens/pantalla_sesion.dart';
import 'package:hanzi_dojo/screens/pantalla_temas.dart';
import 'package:hanzi_dojo/screens/pestana_camino.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/texto_lectura.dart';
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
    carpeta = await Directory.systemTemp.createTemp('meizi_temas');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
  });

  tearDown(() async {
    Idioma.actual.value = Lengua.espanol;
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  test('los 29 temas del temario, en sus cinco grupos, con textos completos en los dos idiomas', () async {
    final temas = await repo.temas();
    expect([for (var g = 1; g <= 5; g++) temas.where((t) => t.grupo == g).length], [6, 8, 5, 6, 4]);
    expect(temas.map((t) => t.caracter).toSet().length, temas.length, reason: 'cada uno con su carácter');
    final titulos = <String>{};
    for (final tema in temas) {
      expect(tema.nivelHsk, 7);
      expect(tema.esTema, isTrue);
      expect(tema.capitulos, greaterThanOrEqualTo(2), reason: tema.titulo);
      for (final texto in await repo.capitulos(tema)) {
        titulos.add(texto.titulo);
        expect(texto.palabras.length, greaterThanOrEqualTo(8), reason: texto.titulo);
        final parrafos = await repo.parrafos(texto.id);
        expect(parrafos.length, greaterThanOrEqualTo(3), reason: texto.titulo);
        final todo = parrafos.map((p) => p.chino).join();
        for (final p in texto.palabras) {
          expect(todo, contains(p.chino), reason: texto.titulo);
          expect([p.pinyin, p.espanol, p.ingles], everyElement(isNotEmpty), reason: p.chino);
        }
        for (final p in parrafos) {
          expect([p.espanol, p.ingles], everyElement(isNotEmpty), reason: p.chino);
          for (final (i, c) in p.caracteres.indexed) {
            if (esHan(c)) expect(p.pinyin[i], isNotEmpty, reason: '$c en ${p.chino}');
          }
        }
        expect(await repo.preguntasDeCapitulo(texto.id), hasLength(3), reason: texto.titulo);
      }
    }
    expect(titulos.length, temas.fold(0, (n, t) => n + t.capitulos), reason: 'títulos repetidos');
  });

  test('en inglés salen los títulos, las palabras y las traducciones en inglés', () async {
    final tema = (await repo.temas()).first;
    final texto = (await repo.capitulos(tema)).first;
    final parrafo = (await repo.parrafos(texto.id)).first;
    expect([tema.traducido, texto.traducido, parrafo.traduccion], [tema.tituloEs, texto.tituloEs, parrafo.espanol]);
    final descripcion = tema.descripcion;
    Idioma.actual.value = Lengua.ingles;
    expect([tema.traducido, texto.traducido, parrafo.traduccion], [tema.tituloEn, texto.tituloEn, parrafo.ingles]);
    expect(texto.palabras.first.significado, texto.palabras.first.ingles);
    expect(tema.descripcion, isNot(descripcion));
    // Los libros solo están en español: nunca salen vacíos.
    final libro = (await repo.libros()).first;
    expect(libro.traducido, libro.tituloEs);
    expect((await repo.capitulos(libro)).first.palabras.first.significado, isNotEmpty);
  });

  test('todo suena con las grabaciones, aunque el teléfono no tenga voz china', () async {
    final silabas = File('assets/audio/silabas.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
    final palabras = File('assets/audio/palabras.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
    final lecturas = Audio.leerLecturas(File('assets/audio/lecturas.txt').readAsStringSync());
    final faltan = <String>{};
    for (final tema in await repo.temas()) {
      for (final texto in await repo.capitulos(tema)) {
        for (final p in await repo.parrafos(texto.id)) {
          final plan = Audio.planDeLectura(p.chino,
              pinyin: p.pinyin, palabras: palabras, silabas: silabas, lecturas: lecturas);
          if (plan.cubiertos < plan.caracteres) faltan.add(p.chino);
        }
      }
    }
    expect(faltan, isEmpty);
  });

  test('no son libros: ni en la lista ni en el logro de la biblioteca', () async {
    expect((await repo.libros()).any((l) => l.esTema), isFalse);
    final antes = await repo.datosLogros();
    final tema = (await repo.temas()).first;
    for (final texto in await repo.capitulos(tema)) {
      await repo.marcarCapitulo(tema.clave, texto.orden);
    }
    expect((await repo.temas()).first.terminado, isTrue);
    final despues = await repo.datosLogros();
    expect((despues.librosTerminados, despues.totalLibros), (0, antes.totalLibros));
    expect(antes.totalLibros, (await repo.libros()).length);
    // Pero sí es lo último que leíste.
    expect((await repo.ultimaLectura())?.$1.clave, tema.clave);
  });

  test('de sus palabras se practican las que no has visto', () async {
    final texto = (await repo.capitulos((await repo.temas()).first)).first;
    final antes = await repo.palabrasSinPracticar(texto);
    expect(antes, isNotEmpty);
    final palabra = (await repo.palabra(antes.first))!;
    expect(texto.palabras.map((p) => p.chino), contains(palabra.palabra));
    await repo.registrarPalabra(palabra, Calificacion.facil);
    expect(await repo.palabrasSinPracticar(texto), antes.skip(1));
  });

  group('En pantalla', () {
    Future<void> esperar(WidgetTester tester, [int veces = 12]) async {
      for (var i = 0; i < veces; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> abrir(WidgetTester tester, Widget pantalla, {double letra = 1.3}) async {
      // Un teléfono chico y con letra grande: nada debe salirse.
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = letra;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
      await esperar(tester);
    }

    Future<void> cerrar(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    Future<void> verYTocar(WidgetTester tester, Finder que) async {
      await tester.scrollUntilVisible(que, 250, scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(que);
      await tester.pump();
      await tester.tap(que);
      await esperar(tester);
    }

    testWidgets('de «Leer» a los temas, y de ahí a un texto', (tester) async {
      final temas = (await tester.runAsync(repo.temas))!;
      await abrir(tester, const PantallaBiblioteca());
      await verYTocar(tester, find.text('Textos por temas'));
      expect(find.byType(PantallaTemas), findsOneWidget);
      for (final g in [1, 2, 3, 4, 5]) {
        await tester.scrollUntilVisible(find.text(nombreDeGrupo(g)), 250, scrollable: find.byType(Scrollable).last);
      }
      final tema = temas.last;
      await tester.scrollUntilVisible(find.text(tema.tituloEs), 250, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text(tema.tituloEs));
      await esperar(tester);
      expect(tester.widget<PantallaLibro>(find.byType(PantallaLibro)).libro.clave, tema.clave);
      await verYTocar(tester, find.text('Empezar a leer'));
      expect(find.byType(PantallaLectura), findsOneWidget);
      expect(find.text('Texto 1 de 2'), findsOneWidget);
      await cerrar(tester);
    });

    testWidgets('un texto: su lista de palabras se abre, se termina y se practica', (tester) async {
      final (tema, textos) = (await tester.runAsync(() async {
        final tema = (await repo.temas()).first;
        return (tema, await repo.capitulos(tema));
      }))!;
      await abrir(tester, PantallaLectura(libro: tema, capitulos: textos, indice: 0));
      final palabra = textos.first.palabras.first;
      expect(find.textContaining(palabra.espanol), findsNothing);
      await tester.tap(find.text('Palabras de este texto: ${textos.first.palabras.length}'));
      await esperar(tester, 3);
      expect(find.textContaining(palabra.espanol), findsOneWidget);

      await verYTocar(tester, find.text('Terminé este texto'));
      expect(find.text('Texto leído'), findsOneWidget);
      expect((await tester.runAsync(repo.temas))!.first.capitulosLeidos, 1);

      final sinVer = (await tester.runAsync(() => repo.palabrasSinPracticar(textos.first)))!;
      final cuantas = sinVer.length.clamp(0, 10);
      await verYTocar(tester, find.text('Practicar $cuantas palabras'));
      final plan = tester.widget<PantallaSesion>(find.byType(PantallaSesion)).plan!;
      expect(plan.nuevos.map((e) => e.id), sinVer.take(10));
      await cerrar(tester);
    });

    testWidgets('en el camino siguen a HSK 6, con su avance', (tester) async {
      await tester.runAsync(() async {
        final temas = await repo.temas();
        await repo.marcarCapitulo(temas[0].clave, 1);
        await repo.marcarCapitulo(temas[0].clave, 2);
        await repo.marcarCapitulo(temas[1].clave, 1);
      });
      await abrir(tester, Scaffold(body: PestanaCamino(onProgreso: () {})));
      await tester.tap(find.byTooltip('Ir a otro nivel'));
      await esperar(tester, 4);
      expect(find.widgetWithText(PopupMenuItem<int>, '1 de 29'), findsOneWidget);
      await tester.tap(find.widgetWithText(PopupMenuItem<int>, 'HSK 7-9, por temas'));
      await esperar(tester, 4);
      final temas = (await tester.runAsync(repo.temas))!;
      expect(find.text('1 de 2 textos'), findsOneWidget);
      await tester.tap(find.text(temas[1].tituloEs));
      await esperar(tester);
      expect(find.byType(PantallaLibro), findsOneWidget);
      await verYTocar(tester, find.text('Seguir: texto 2'));
      expect(find.text('Texto 2 de 2'), findsOneWidget);
      await cerrar(tester);
    });
  });
}
