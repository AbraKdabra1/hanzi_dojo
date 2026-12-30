// «Tu tono» y «Sonidos parecidos»: la curva de la voz, a qué tono se parece, los
// pares de sonidos y las dos pantallas (con un micrófono de mentira que «dice»
// voces hechas con matemáticas).

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/pares.dart';
import 'package:hanzi_dojo/datos/practica.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_hablar.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/helpers/juez_tono.dart';
import 'package:hanzi_dojo/helpers/tono_voz.dart';
import 'package:hanzi_dojo/plataforma/microfono.dart';
import 'package:hanzi_dojo/screens/pantalla_pares.dart';
import 'package:hanzi_dojo/screens/pantalla_tu_tono.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/ejercicio.dart';
import 'package:hanzi_dojo/widgets/grabador.dart';
import 'package:hanzi_dojo/widgets/grafica_tono.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ayudas.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

/// Deja correr lo que espera a la base (de verdad) y un cuadro.
Future<void> respirar(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
  await tester.pump(const Duration(milliseconds: 40));
}

Future<void> hasta(WidgetTester tester, Finder que) async {
  for (var i = 0; i < 400 && que.evaluate().isEmpty; i++) {
    await respirar(tester);
  }
  expect(que, findsWidgets);
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> toca(WidgetTester tester, Finder que) async {
  await tester.ensureVisible(que);
  await tester.pump();
  await tester.tap(que);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('la curva de la voz', () {
    test('sigue una nota fija en voces graves y agudas, y a cualquier tasa de muestreo', () {
      for (final hz in [85.0, 130.0, 210.0, 320.0, 430.0]) {
        for (final tasa in [16000, 44100, 48000]) {
          final (tono, problema) = seguirTono(voz((_) => 0, centro: hz, tasa: tasa));
          expect(problema, isNull, reason: '$hz Hz a $tasa');
          final v = [for (final t in tono) ?t]..sort();
          expect(v.length, greaterThan(30));
          expect(v[v.length ~/ 2], closeTo(12 * log(hz / 100) / ln2, 0.3), reason: '$hz Hz a $tasa');
        }
      }
    });

    test('la curva no cambia con la altura de la voz ni con la rapidez', () {
      final (a, _) = CurvaTono.de(voz(tonoDe(4), centro: 110, ms: 700));
      final (b, _) = CurvaTono.de(voz(tonoDe(4), centro: 260, ms: 350));
      for (var i = 0; i < CurvaTono.puntos; i++) {
        expect(a!.valores[i], closeTo(b!.valores[i], 1.2), reason: 'punto $i');
      }
      expect(a!.valores.reduce((x, y) => x + y), closeTo(0, 1e-6));
    });

    test('silencio, ruido y grabaciones muy cortas no dan una curva', () {
      expect(CurvaTono.de(voz((_) => 0, ms: 0, ruido: 0.0005)).$2, ProblemaVoz.silencio);
      expect(CurvaTono.de(VozGrabada(Int16List(0), 16000)).$2, ProblemaVoz.silencio);
      expect(CurvaTono.de(voz((_) => 0, ms: 0, ruido: 0.3)).$1, isNull);
    });

    test('se guarda en un byte por punto', () {
      final (c, _) = CurvaTono.de(voz(tonoDe(3)));
      final b = c!.aBytes();
      expect(b, hasLength(CurvaTono.puntos));
      final otra = CurvaTono.desdeBytes(b);
      for (var i = 0; i < CurvaTono.puntos; i++) {
        expect(otra.valores[i], closeTo(c.valores[i], 0.051));
      }
    });

    test('para oírla se recorta el silencio y sube el volumen', () {
      final v = voz((_) => 0, ms: 300);
      final baja = VozGrabada(Int16List.fromList([for (final x in v.muestras) x ~/ 10]), v.tasa);
      final lista = paraOir(baja);
      expect(lista.muestras.length, lessThan(baja.muestras.length));
      expect(lista.muestras.map((x) => x.abs()).reduce(max),
          greaterThan(4 * baja.muestras.map((x) => x.abs()).reduce(max)));
    });
  });

  group('a qué tono se parece', () {
    test('reconoce los cuatro tonos en una voz de hombre y en una de mujer', () {
      for (final centro in [105.0, 220.0]) {
        for (var t = 1; t <= 4; t++) {
          final (c, _) = CurvaTono.de(voz(tonoDe(t), centro: centro));
          final j = JuezTono.juzgar(c!, [t]).single;
          expect((j.juicio, j.parecido), (JuicioTono.bien, t), reason: 'tono $t a $centro Hz');
        }
      }
    });

    test('nota cuando dices otro', () {
      final (cuarto, _) = CurvaTono.de(voz(tonoDe(4)));
      final j = JuezTono.juzgar(cuarto!, [2]).single;
      expect((j.juicio, j.parecido, j.esperado), (JuicioTono.otro, 4, 2));
    });

    test('dos terceros seguidos se dicen 2.º + 3.º', () {
      expect(JuezTono.comoSuenan([3, 3]), [2, 3]);
      expect(JuezTono.comoSuenan([3, 4]), [3, 4]);
      expect(JuezTono.puede([3, 3]), isTrue);
      expect(JuezTono.puede([1, 2, 3]), isFalse, reason: 'tres sílabas no se juzgan');
    });

    test('las probabilidades suman 1', () {
      final (c, _) = CurvaTono.de(voz(tonoDe(2)));
      for (final n in [1, 2]) {
        expect(JuezTono.probabilidades(c!, n).values.reduce((a, b) => a + b), closeTo(1, 1e-9));
      }
    });
  });

  group('con la base de verdad', () {
    late BaseDatos base;
    late Repositorio repo;
    late Directory carpeta;
    late Set<String> grabadas;

    setUp(() async {
      Voz.desactivada = true;
      grabadas = File('assets/audio/silabas.txt').readAsLinesSync().map((s) => s.trim()).toSet();
      carpeta = await Directory.systemTemp.createTemp('tono');
      base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
      repo = Repositorio(base);
    });
    tearDown(() async {
      await base.cerrar();
      await carpeta.delete(recursive: true);
    });

    Future<void> abrir(WidgetTester tester, Widget pantalla) async {
      // Un teléfono chico: nada debe salirse.
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
    }

    test('cada palabra para decir trae una curva que la app da por buena', () async {
      for (final silabas in [1, 2]) {
        final palabras = await repo.palabrasParaDecir(nivel: 7, silabas: silabas, cantidad: 300);
        expect(palabras.length, greaterThan(250));
        for (final p in palabras) {
          final j = JuezTono.juzgar(p.nativa, p.palabra.tonos);
          expect(j.every((s) => s.juicio == JuicioTono.bien), isTrue, reason: p.palabra.palabra);
        }
      }
      expect(await repo.palabrasParaDecir(nivel: 1, silabas: 1), hasLength(10));
    });

    test('cada contraste tiene preguntas de sobra, con grabación y el mismo tono', () async {
      for (final c in Contraste.values) {
        final pares = await repo.paresDe(c, grabadas);
        expect(pares.length, greaterThanOrEqualTo(8), reason: c.name);
        for (final p in pares) {
          expect(p.a.clave[p.a.clave.length - 1], p.b.clave[p.b.clave.length - 1]);
          expect(p.a.clave, isNot(p.b.clave));
          expect(grabadas, containsAll([p.a.archivo, p.b.archivo]));
        }
        // ignore: avoid_print
        print('${c.name}: ${pares.length}');
      }
    });

    test('el contraste difícil es en el que más fallas', () async {
      expect(await repo.contrasteDificil(), isNull);
      for (var i = 0; i < 6; i++) {
        await repo.registrarEjercicio(TipoEjercicio.pares, 'nNg:jin1', correcto: i.isEven);
        await repo.registrarEjercicio(TipoEjercicio.pares, 'zhJ:ji1', correcto: true);
      }
      expect(await repo.contrasteDificil(), Contraste.nNg);
    });

    testWidgets('«Tu tono»: decirlo bien, decir otro, y sin permiso', (tester) async {
      var dices = 1;
      final mic = MicrofonoDeMentira(() => voz(tonoDe(dices)));
      Microfono.actual = mic;
      await abrir(tester, const PantallaTuTono(nivel: 1));
      await hasta(tester, find.byType(GraficaTono));

      Future<void> decir({required bool bien}) async {
        final silaba = tester.widget<PinyinPorTonos>(find.byType(PinyinPorTonos)).silabas.single;
        final tono = int.parse(silaba[silaba.length - 1]);
        dices = bien ? tono : (tono == 4 ? 2 : 4);
        await toca(tester, find.byIcon(Icons.mic_rounded));
        await hasta(tester, find.text('Siguiente'));
      }

      await decir(bien: true);
      expect(find.text('¡Ese es!'), findsOneWidget);
      expect(mic.abierto, 0, reason: 'el micrófono se suelta solo al callarte');
      await toca(tester, find.widgetWithText(OutlinedButton, 'La tuya'));
      await respirar(tester);
      expect(mic.tocadas, 1);
      await toca(tester, find.text('Siguiente'));
      await respirar(tester);

      await decir(bien: false);
      expect(find.textContaining('sonó a'), findsOneWidget);
      await toca(tester, find.text('Siguiente'));
      await respirar(tester);
      await respirar(tester);
      final filas = await tester.runAsync(
          () => base.db.query('ejercicios', where: 'tipo = ?', whereArgs: [TipoEjercicio.decirTono], orderBy: 'id'));
      expect(filas!.map((f) => f['resultado']), [1, 0]);

      mic.inicio = InicioGrabacion.sinPermiso;
      await toca(tester, find.byIcon(Icons.mic_rounded));
      await hasta(tester, find.textContaining('permiso del micrófono'));
      expect(find.text('Saltar'), findsOneWidget, reason: 'se puede seguir sin micrófono');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('«Sonidos parecidos»: contestar, grabarse y seguir', (tester) async {
      final mic = MicrofonoDeMentira(() => voz(tonoDe(1)));
      Microfono.actual = mic;
      await abrir(tester, const PantallaPares(contraste: Contraste.zhJ));
      await hasta(tester, find.byType(BotonOpcion));
      await toca(tester, find.byType(BotonOpcion).first);
      await hasta(tester, find.byType(BotonGrabar));
      expect(find.text(Contraste.zhJ.consejo), findsOneWidget);
      await toca(tester, find.byIcon(Icons.mic_rounded));
      await hasta(tester, find.text('Oír las dos voces'));
      expect(mic.tocadas, 1, reason: 'tu voz suena en cuanto terminas');
      await toca(tester, find.text('Siguiente'));
      expect(find.text('¿Cuál escuchaste?'), findsOneWidget);
      final filas =
          await tester.runAsync(() => base.db.query('ejercicios', where: 'tipo = ?', whereArgs: [TipoEjercicio.pares]));
      expect(filas!.single['elemento'], startsWith('zhJ:'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('«Tu tono»: pasar a otra palabra a media grabación no la califica', (tester) async {
      final mic = MicrofonoDeMentira(() => voz(tonoDe(1)))..hablando = true;
      Microfono.actual = mic;
      await abrir(tester, const PantallaTuTono(nivel: 1));
      await hasta(tester, find.byType(GraficaTono));
      await toca(tester, find.byIcon(Icons.mic_rounded));
      await respirar(tester);
      expect(mic.abierto, 1);
      await toca(tester, find.text('Saltar'));
      expect(mic.abierto, 0);
      mic.hablando = false;
      for (var i = 0; i < 250; i++) {
        await respirar(tester);
      }
      expect(find.text('Saltar'), findsOneWidget, reason: 'la palabra nueva no se ha dicho');
      expect(find.text('Siguiente'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('al salir a media grabación se suelta el micrófono', (tester) async {
      final mic = MicrofonoDeMentira(() => null);
      Microfono.actual = mic;
      await abrir(tester, const PantallaTuTono(nivel: 1));
      await hasta(tester, find.byType(GraficaTono));
      await toca(tester, find.byIcon(Icons.mic_rounded));
      expect(mic.abierto, 1);
      await tester.pumpWidget(const SizedBox());
      expect(mic.abierto, 0);
    });
  });
}
