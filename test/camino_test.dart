// El camino: el contenido de sus unidades (que toda pregunta tenga una sola
// respuesta y todo suene), cuál toca, cómo se terminan y se saltan, el pétalo
// caído, el respaldo, la migración, y una unidad entera en pantalla.
//   flutter test test/camino_test.dart

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/examen.dart';
import 'package:hanzi_dojo/datos/frases.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
import 'package:hanzi_dojo/datos/repositorio_diario.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/respaldo.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/screens/pantalla_paso.dart';
import 'package:hanzi_dojo/screens/pantalla_unidad.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/ejercicio.dart';
import 'package:hanzi_dojo/widgets/lienzo_escritura.dart';
import 'package:hanzi_dojo/widgets/tarjeta_dialogo.dart';
import 'package:hanzi_dojo/widgets/tarjeta_escribir.dart';
import 'package:hanzi_dojo/widgets/tarjeta_frase.dart';
import 'package:hanzi_dojo/widgets/tarjeta_gramatica.dart';
import 'package:hanzi_dojo/widgets/tarjeta_lectura.dart';
import 'package:hanzi_dojo/widgets/tarjeta_parrafo.dart';
import 'package:hanzi_dojo/widgets/tarjeta_palabra.dart';
import 'package:hanzi_dojo/widgets/tarjeta_pregunta.dart';
import 'package:hanzi_dojo/widgets/tarjeta_teclado.dart';
import 'package:path/path.dart' as p;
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
    carpeta = await Directory.systemTemp.createTemp('meizi_camino');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
  });

  tearDown(() async {
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  group('El contenido', () {
    // Lo que pide el temario en cada nivel. Las que faltan desde HSK 2 para
    // llegar a sus 200, 500, 1000, 1600 y 1800 (过 guò, 还 huán, 长 zhǎng…) se
    // escriben igual que otras y las enseña la gramática.
    const temario = {
      1: (unidades: 25, palabras: 300, puntos: (1, 70), letras: 75),
      2: (unidades: 20, palabras: 197, puntos: (71, 148), letras: 25),
      3: (unidades: 35, palabras: 491, puntos: (149, 244), letras: 150),
      4: (unidades: 50, palabras: 990, puntos: (245, 339), letras: 150),
      5: (unidades: 64, palabras: 1579, puntos: (340, 409), letras: 150),
      6: (unidades: 72, palabras: 1776, puntos: (410, 459), letras: 150),
    };

    test('cada nivel trae todas sus palabras, su gramática, sus diálogos y sus lecturas', () async {
      final camino = await repo.camino();
      expect(camino.niveles, temario.keys);
      expect(camino.unidades.map((u) => u.id), [
        for (final MapEntry(key: n, value: t) in temario.entries)
          for (var i = 1; i <= t.unidades; i++) n * 100 + i,
      ]);
      final palabras = <String>{};
      final deNivel = {for (final n in temario.keys) n: 0}, letras = {...deNivel};
      for (final u in camino.unidades) {
        final c = await repo.contenidoDeUnidad(u.id);
        expect(c.palabras.length, inInclusiveRange(8, u.nivel < 4 ? 17 : 26), reason: u.titulo);
        deNivel[u.nivel] = deNivel[u.nivel]! + c.palabras.length;
        letras[u.nivel] = letras[u.nivel]! + c.caracteres.length;
        expect(u.conLectura, u.nivel >= 2, reason: u.titulo);
        expect(c.lectura != null, u.conLectura, reason: u.titulo);
        if (c.lectura case final l?) {
          expect(l.titulo, isNotEmpty);
          expect(l.oraciones.length, greaterThanOrEqualTo(4), reason: u.titulo);
          expect(l.preguntas, hasLength(Examen.formatosNuevos[u.nivel]!.preguntasPorTexto), reason: u.titulo);
          expect(l.parrafo != null, u.nivel >= nivelConParrafo, reason: u.titulo);
          if (l.parrafo case final p?) {
            expect(p.consigna, isNotEmpty);
            expect(p.palabras.toSet(), hasLength(greaterThanOrEqualTo(3)), reason: u.titulo);
          }
          expect(l.silabas.length, l.chino.length, reason: u.titulo);
          expect(c.oraciones.toSet().intersection(l.oraciones.toSet()), isEmpty);
          for (final p in l.preguntas) {
            expect(p.opcionesEs.toSet(), hasLength(3), reason: p.preguntaEs);
            expect(p.opcionesEn.toSet(), hasLength(3), reason: p.preguntaEn);
          }
        }
        expect(palabras.intersection({for (final p in c.palabras) p.palabra}), isEmpty, reason: u.titulo);
        palabras.addAll(c.palabras.map((p) => p.palabra));
        expect(c.palabras.every((p) => p.breveEs!.isNotEmpty && p.breveEn!.isNotEmpty), isTrue, reason: u.titulo);
        expect(c.gramatica, isNotEmpty, reason: u.titulo);
        expect(c.gramatica.every((g) => g.ejemplos.length >= 2), isTrue, reason: u.titulo);
        expect(c.dialogo.length, greaterThanOrEqualTo(4), reason: u.titulo);
        expect(c.dialogo.every((l) => l.quien.isNotEmpty && l.quienPinyin.isNotEmpty), isTrue);
        expect(c.caracteres.length, inInclusiveRange(1, 5), reason: u.titulo);
        expect(c.caracteres.every((x) => x.trazosSvg.isNotEmpty), isTrue, reason: u.titulo);
        // Quien va siguiéndolo solo conoce lo anterior: los distractores salen
        // de ahí.
        expect(c.anteriores.length, palabras.length - c.palabras.length);
      }
      for (final MapEntry(key: n, value: t) in temario.entries) {
        expect(deNivel[n], t.palabras, reason: 'HSK $n');
        expect(letras[n], t.letras, reason: 'HSK $n');
        final filas = await base.db.rawQuery(
            'SELECT g.puntos FROM c.gramatica g JOIN c.unidades u ON u.id = g.unidad_id WHERE u.nivel = ?', [n]);
        expect({
          for (final f in filas) ...(f['puntos'] as String).split(' ').where((x) => x.isNotEmpty).map(int.parse),
        }, {
          for (var i = t.puntos.$1; i <= t.puntos.$2; i++) i,
        });
      }
      expect(await repo.caracteresAMano(2), hasLength(100));
      expect(await repo.caracteresAMano(3), hasLength(250));
      expect(await repo.caracteresAMano(4), hasLength(400));
      expect(await repo.caracteresAMano(5), hasLength(550));
      expect(await repo.caracteresAMano(6), hasLength(700));
    });

    for (final nivel in temario.keys) {
      test('HSK $nivel: en todos los pasos, cada pregunta tiene una sola respuesta', () async {
        final azar = Random(3);
        for (final u in (await repo.camino()).unidades.where((u) => u.nivel == nivel)) {
          final c = await repo.contenidoDeUnidad(u.id);
          for (final paso in u.susPasos) {
            for (var vuelta = 0; vuelta < 4; vuelta++) {
              final fichas = armarPaso(paso, c, azar);
              final donde = '${u.titulo} · ${paso.name}';
              expect(fichas, isNotEmpty, reason: donde);
              for (final f in fichas) {
                switch (f) {
                  case FichaPregunta(:final pregunta):
                    expect(pregunta.opciones, hasLength(4), reason: '$donde ${pregunta.objetivo.palabra}');
                    expect(pregunta.opciones.map((o) => PreguntaCamino.claveGlosa(o.breve)).toSet(), hasLength(4),
                        reason: '$donde ${pregunta.objetivo.palabra}');
                    expect(pregunta.opciones.map((o) => o.claves.join(' ')).toSet(), hasLength(4), reason: donde);
                    expect(pregunta.opciones[pregunta.correcta], pregunta.objetivo);
                  case FichaOracion(:final oracion, armar: false, :final otras):
                    final q = PreguntaFrase.armar(oracion, otras, azar);
                    expect(q.opciones.length, greaterThanOrEqualTo(3), reason: '$donde ${oracion.chino}');
                    expect(q.opciones.map((o) => o.traduccion).toSet(), hasLength(q.opciones.length),
                        reason: '$donde ${oracion.chino}');
                  case FichaOracion(:final oracion, :final otras):
                    final a = ArmarFrase.armar(oracion, otras, azar);
                    expect(a.esCorrecta(oracion.palabras), isTrue, reason: '$donde ${oracion.chino}');
                  case FichaTeclado(:final oracion):
                    expect(ArmarFrase.bienTecleada(oracion, oracion.chino), isTrue, reason: '$donde ${oracion.chino}');
                  case FichaComprension(:final lectura, :final pregunta):
                    final original = lectura.preguntas.firstWhere((p) => p.id == pregunta.id);
                    expect(pregunta.opcionesEs[pregunta.correcta], original.opcionesEs.first);
                    expect(pregunta.opcionesEn[pregunta.correcta], original.opcionesEn.first);
                  default:
                }
              }
              if (paso == PasoUnidad.prueba) {
                expect(fichas, hasLength(preguntasDePrueba), reason: donde);
                expect(fichas.every((f) => f.sePregunta), isTrue, reason: donde);
              }
              if (paso == PasoUnidad.escribir) {
                expect(fichas.whereType<FichaTeclado>(), hasLength(u.nivel >= 2 ? oracionesConTeclado : 0), reason: donde);
              }
            }
          }
          // «Palabras»: todas salen y todas entran a los repasos.
          final fichas = armarPaso(PasoUnidad.palabras, c, azar);
          expect([for (final f in fichas) if (f is FichaPalabra) f.palabra.palabra], c.palabras.map((x) => x.palabra));
          expect({
            for (final f in fichas)
              if (f is FichaPregunta && f.registra) f.pregunta.objetivo.palabra,
          }, {
            for (final x in c.palabras)
              if (!x.esParticula) x.palabra,
          });
        }
      });
    }

    test('todo suena con las grabaciones, aunque el teléfono no tenga voz china', () async {
      final silabas = File('assets/audio/silabas.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
      final palabras = File('assets/audio/palabras.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
      final lecturas = Audio.leerLecturas(File('assets/audio/lecturas.txt').readAsStringSync());
      final faltan = <String>[];
      // La r de 哪儿 y 这儿 no está grabada: con las grabaciones suena 哪, 这.
      bool cabal(String texto, PlanLectura plan) => plan.caracteres - plan.cubiertos <= '儿'.allMatches(texto).length;
      for (final u in (await repo.camino()).unidades) {
        final c = await repo.contenidoDeUnidad(u.id);
        for (final o in [...c.oraciones, ...?c.lectura?.oraciones]) {
          expect(o.silabas.length, o.chino.runes.length, reason: o.chino);
          expect(o.palabras.map((x) => x.chino).join(), o.chino.replaceAll(RegExp(r'[^\p{Script=Han}]', unicode: true), ''));
          final plan = Audio.planDeLectura(o.chino,
              pinyin: o.silabas, palabras: palabras, silabas: silabas, lecturas: lecturas);
          if (!cabal(o.chino, plan)) faltan.add(o.chino);
        }
        for (final x in c.palabras) {
          final plan = Audio.planDeLectura(x.palabra,
              pinyin: x.pinyinPorCaracter, palabras: palabras, silabas: silabas, lecturas: lecturas);
          if (!cabal(x.palabra, plan)) faltan.add(x.palabra);
        }
      }
      expect(faltan, isEmpty);
    });
  });

  group('Tu avance', () {
    final hoy = DateTime(2026, 12, 20, 9);

    Future<void> hacer(int unidad, List<PasoUnidad> pasos, {DateTime? ahora}) async {
      for (final x in pasos) {
        await repo.terminarPaso(unidad, x, ahora: ahora ?? hoy);
      }
    }

    test('se empieza por la primera; los pasos la llenan y la prueba la abre', () async {
      expect((await repo.unidadActual())!.id, 101);
      await hacer(101, [PasoUnidad.oir, PasoUnidad.palabras]);
      var u = (await repo.unidadActual())!;
      expect((u.id, u.hechos, u.aMedias, u.siguiente), (101, 2, true, PasoUnidad.armar));
      await hacer(101, [PasoUnidad.armar, PasoUnidad.escribir, PasoUnidad.decir, PasoUnidad.prueba]);
      final camino = await repo.camino(ahora: hoy);
      expect(camino.unidades.first.terminada, isTrue);
      expect(camino.unidades.first.saltada, isFalse);
      expect(camino.actual!.id, 102);
      expect(camino.abiertas, 1);
      // Repetir un paso no la cierra ni la vuelve a contar.
      await hacer(101, [PasoUnidad.oir]);
      expect((await repo.camino(ahora: hoy)).unidades.first.terminada, isTrue);
    });

    test('aprobar solo la prueba la salta, y sus palabras entran a tus repasos', () async {
      final conocida = (await repo.contenidoDeUnidad(105)).palabras.first;
      await repo.registrarPalabra(conocida, Calificacion.medio, ahora: hoy);
      await hacer(105, [PasoUnidad.prueba]);
      final u = (await repo.camino(ahora: hoy)).unidades.firstWhere((u) => u.id == 105);
      expect((u.terminada, u.saltada), (true, true));
      // Sigue desde ahí, no desde el principio.
      expect((await repo.unidadActual(ahora: hoy))!.id, 106);
      final palabras = (await repo.contenidoDeUnidad(105)).palabras;
      expect(palabras.every((x) => x.progreso != null), isTrue);
      // La que ya practicabas conserva su fecha; las demás vuelven más tarde.
      expect(palabras.first.progreso!.vecesVisto, 1);
      expect(palabras[1].progreso!.proximoRepaso.isAfter(palabras.first.progreso!.proximoRepaso), isTrue);
    });

    test('la lectura cuenta solo en las unidades que la traen', () async {
      final sinPrueba = [for (final x in PasoUnidad.values) if (x != PasoUnidad.prueba) x];
      await hacer(201, sinPrueba);
      var u = (await repo.unidadActual())!;
      expect((u.id, u.hechos, u.susPasos.length, u.siguiente), (201, 6, 7, PasoUnidad.prueba));
      await hacer(201, [PasoUnidad.prueba]);
      // Sin la lectura, la 202 queda como saltada; con todo, la 201 no.
      await hacer(202, [for (final x in PasoUnidad.values) if (x != PasoUnidad.leer) x]);
      final camino = await repo.camino(ahora: hoy);
      expect(camino.unidades.firstWhere((u) => u.id == 201).saltada, isFalse);
      expect(camino.unidades.firstWhere((u) => u.id == 202).saltada, isTrue);
      expect(camino.unidades.first.susPasos, isNot(contains(PasoUnidad.leer)));
      // Al terminar HSK 1 sigue HSK 2.
      await base.db.delete('progreso_unidades');
      await terminarCamino(base, hasta: 125);
      u = (await repo.unidadActual())!;
      expect((u.id, u.siguiente), (201, PasoUnidad.oir));
    });

    test('para teclear salen oraciones de lo que ya empezaste', () async {
      Future<Set<int>> unidades() async {
        final ids = [for (final o in await repo.oracionesParaTeclear(500)) o.id];
        final filas = await base.db.rawQuery('SELECT DISTINCT unidad_id FROM c.oraciones WHERE id IN (${ids.join(',')})');
        return {for (final f in filas) f['unidad_id'] as int};
      }

      expect(await unidades(), {101});
      await hacer(103, [PasoUnidad.oir]);
      expect(await unidades(), {101, 103});
      final diez = await repo.oracionesParaTeclear(10);
      expect(diez.map((o) => o.chino).toSet(), hasLength(10));
      expect(diez.every(seTeclea), isTrue);
    });

    test('la que dejaste a medias va antes; y al terminar todas ya no toca ninguna', () async {
      await hacer(103, [PasoUnidad.prueba]);
      await hacer(102, [PasoUnidad.oir], ahora: hoy.add(const Duration(hours: 1)));
      expect((await repo.unidadActual())!.id, 102);
      await base.db.delete('progreso_unidades');
      await terminarCamino(base);
      expect(await repo.unidadActual(), isNull);
      // Las que falten antes de la última también cuentan.
      await base.db.delete('progreso_unidades', where: 'unidad = 104');
      expect((await repo.unidadActual())!.id, 104);
    });

    test('las de un nivel más bajo que el tuyo se dan por sabidas', () async {
      await repo.guardarNivelDiario(2);
      final camino = await repo.camino();
      expect(camino.unidades.where((u) => u.nivel == 1).every((u) => u.abierta && !u.terminada), isTrue);
      expect(camino.unidades.where((u) => u.nivel == 1).any((u) => u.olvidandose), isFalse);
    });

    test('si dejas de repasar sus palabras se le cae un pétalo, y al repasarlas vuelve', () async {
      for (final x in (await repo.contenidoDeUnidad(101)).palabras) {
        await repo.registrarPalabra(x, Calificacion.medio, ahora: hoy);
      }
      await hacer(101, PasoUnidad.values);
      Future<Unidad> primera(DateTime t) async => (await repo.camino(ahora: t)).unidades.first;
      expect((await primera(hoy)).olvidandose, isFalse);
      final despues = hoy.add(const Duration(days: 25));
      expect((await primera(despues)).olvidandose, isTrue);
      expect((await primera(despues)).abierta, isTrue); // nunca se cierra
      final plan = await repo.repasoDeUnidad(101);
      expect(plan.repasos, hasLength((await repo.contenidoDeUnidad(101)).palabras.length));
      for (final e in plan.repasos) {
        await repo.registrarPalabra((await repo.palabra(e.id))!, Calificacion.medio, ahora: despues);
      }
      expect((await primera(despues)).olvidandose, isFalse);
    });

    test('mientras sigues el camino, lo nuevo sale solo de las unidades', () async {
      expect((await repo.planDelDia()).nuevos, isEmpty);
      await terminarCamino(base);
      expect((await repo.planDelDia()).nuevos, isNotEmpty);
    });

    test('las respuestas del camino cuentan para tu meta de hoy', () async {
      final antes = await repo.actividadHoy();
      await repo.anotarEnCamino('oracion:1', correcto: true);
      await repo.anotarEnCamino('decir:2', correcto: true);
      expect(await repo.actividadHoy(), antes + 2);
    });

    test('viaja con el respaldo', () async {
      await hacer(101, PasoUnidad.values);
      await hacer(102, [PasoUnidad.oir]);
      final copia = await Respaldo.exportar(base.db);
      await base.db.delete('progreso_unidades');
      await Respaldo.importar(base, Respaldo.leer(copia));
      final camino = await repo.camino();
      expect(camino.unidades.first.terminada, isTrue);
      expect(camino.actual!.id, 102);
      expect(camino.actual!.hechos, 1);
    });

    test('quien tenía la versión 8 conserva todo y gana la tabla del camino', () async {
      await repo.registrarPalabra((await repo.palabraPorTexto('朋友'))!, Calificacion.medio);
      await base.db.execute('DROP TABLE progreso_unidades');
      await base.db.execute('PRAGMA user_version = 8');
      await base.cerrar();
      base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
      repo = Repositorio(base);
      expect((await repo.unidadActual())!.id, 101);
      expect((await repo.palabraPorTexto('朋友'))!.progreso, isNotNull);
      expect(File(p.join(carpeta.path, 'progreso.db')).existsSync(), isTrue);
    });
  });

  group('En pantalla', () {
    /// Lo que se ve ahora (cada ficha tiene su propia clave).
    Element? ficha() {
      for (final tipo in [
        TarjetaDialogo, TarjetaPalabra, TarjetaPregunta, TarjetaGramatica, TarjetaFrase, TarjetaEscribir, TarjetaDecir, //
        TarjetaTeclado, TarjetaLectura, TarjetaComprension, TarjetaParrafo,
      ]) {
        final e = find.byType(tipo).evaluate().firstOrNull;
        if (e != null) return e;
      }
      return null;
    }

    Future<void> respirar(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 60));
    }

    Future<void> esperarA(WidgetTester tester, bool Function() listo) async {
      for (var i = 0; i < 400 && !listo(); i++) {
        await respirar(tester);
      }
      expect(listo(), isTrue, reason: 'no avanzó');
      await tester.pump(const Duration(milliseconds: 400)); // lo que se anima
    }

    Future<void> abrir(WidgetTester tester, Widget pantalla) async {
      // Un teléfono chico: nada debe salirse.
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
    }

    Future<void> tocar(WidgetTester tester, Finder que) async {
      await tester.ensureVisible(que);
      await tester.pump();
      await tester.tap(que);
      await tester.pump();
    }

    /// Contesta la ficha que se ve ([bien] o mal) y pasa a la siguiente.
    Future<void> contestar(WidgetTester tester, {bool bien = true}) async {
      final antes = ficha()!;
      switch (antes.widget) {
        case TarjetaPregunta(:final pregunta):
          final i = bien ? pregunta.correcta : (pregunta.correcta + 1) % pregunta.opciones.length;
          await tocar(tester, find.byType(BotonOpcion).at(i));
        case final TarjetaFrase t when t.modo == ModoFrase.escuchar:
          await tocar(
              tester,
              bien
                  ? find.widgetWithText(BotonOpcion, t.frase.traduccion)
                  : find.byWidgetPredicate((w) => w is BotonOpcion && w.child is Text && (w.child as Text).data != t.frase.traduccion).first);
        case final TarjetaFrase t:
          // De una sola palabra, se arma con sus caracteres.
          final piezas = t.frase.palabras.length > 1
              ? [for (final x in t.frase.palabras) x.chino]
              : t.frase.palabras.single.chino.split('');
          // Mal: solo la última pieza.
          for (final x in bien ? piezas : [piezas.last]) {
            await tocar(tester, find.text(x).last); // las puestas van arriba
          }
          await tocar(tester, find.text('Comprobar'));
        case final TarjetaTeclado t:
          await tester.enterText(find.byType(TextField), bien ? t.frase.chino : '不是');
          await tester.pump();
          await tocar(tester, find.text('Comprobar'));
        case final TarjetaComprension t:
          expect(find.byType(TextoParaLeer).evaluate().isEmpty, t.oida, reason: 'de oído, sin el texto');
          await tocar(tester, find.byType(BotonOpcion).at(bien ? t.pregunta.correcta : (t.pregunta.correcta + 1) % 3));
          expect(find.byType(TextoParaLeer), findsOneWidget);
        case final TarjetaParrafo t:
          await tester.enterText(find.byType(TextField), t.modelo.chino);
          await tester.pump();
          await tocar(tester, find.text('Comparar con un modelo'));
        case TarjetaEscribir():
          tester.widget<LienzoEscritura>(find.byType(LienzoEscritura)).onCompletado(0);
          await tester.pump();
        case final TarjetaDecir t:
          for (var i = 0; i < t.dialogo.length * 2 && find.text('Siguiente').evaluate().isEmpty; i++) {
            await esperarA(
                tester,
                () => ['Ya la dije: comparar', 'Sí, seguir', 'Siguiente'].any((x) {
                      final b = find.widgetWithText(FilledButton, x);
                      return b.evaluate().isNotEmpty && tester.widget<FilledButton>(b).onPressed != null;
                    }));
            if (find.text('Siguiente').evaluate().isNotEmpty) break;
            final seguir = find.text('Sí, seguir');
            await tocar(tester, seguir.evaluate().isNotEmpty ? seguir : find.text('Ya la dije: comparar'));
          }
        default:
      }
      final boton =
          ['Siguiente', 'Medio', 'Ya lo leí', 'Ya lo oí'].firstWhere((x) => find.text(x).evaluate().isNotEmpty);
      await tocar(tester, find.text(boton));
      await esperarA(tester, () => ficha() != antes);
    }

    Future<int> hastaElFinal(WidgetTester tester, {bool Function(int)? bien}) async {
      await esperarA(tester, () => ficha() != null);
      var n = 0;
      while (ficha() != null) {
        expect(n, lessThan(90), reason: 'el paso no termina');
        await contestar(tester, bien: bien?.call(n) ?? true);
        n++;
      }
      // Guarda y ofrece lo que sigue.
      await esperarA(tester, () => find.text('Terminar').evaluate().isNotEmpty);
      return n;
    }

    for (final (nivel, antes) in [(1, 0), (2, 125), (5, 450), (6, 564)]) {
      testWidgets('HSK $nivel: una unidad entera, paso por paso, hasta que se abre la flor', (tester) async {
        await tester.runAsync(() => terminarCamino(base, hasta: antes));
        final u = (await tester.runAsync(repo.unidadActual))!;
        expect(u.id, nivel * 100 + 1);
        await abrir(tester, PantallaPaso(unidad: u, paso: PasoUnidad.oir));
        for (final paso in u.susPasos) {
          expect(tester.widget<PantallaPaso>(find.byType(PantallaPaso)).paso, paso);
          final n = await hastaElFinal(tester);
          if (paso == PasoUnidad.prueba) {
            expect(n, preguntasDePrueba);
            break;
          }
          expect(find.text('${paso.nombre}: listo'), findsOneWidget);
          await tocar(tester, find.widgetWithText(FilledButton, 'Seguir'));
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(find.text('Se abrió la flor'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Unidad 2'), findsOneWidget);
        await tester.runAsync(() async {
          final hecha = (await repo.camino()).unidades.firstWhere((x) => x.id == u.id);
          expect((hecha.terminada, hecha.saltada), (true, false));
          final c = await repo.contenidoDeUnidad(u.id);
          // Las palabras y los caracteres quedaron en sus repasos, una vez cada uno.
          expect(c.palabras.every((x) => x.progreso?.vecesVisto == 1), isTrue);
          expect(c.caracteres.every((x) => x.progreso != null), isTrue);
          // Lo que escribiste se guarda.
          if (c.lectura case LecturaCamino(parrafo: _?, :final chino)) expect(await repo.parrafoEscrito(u.id), chino);
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      }, timeout: const Timeout(Duration(minutes: 3)));
    }

    testWidgets('la lectura: al tocar una oración se ve su ayuda', (tester) async {
      await tester.runAsync(() => terminarCamino(base, hasta: 125));
      final u = (await tester.runAsync(repo.unidadActual))!;
      final l = (await tester.runAsync(() => repo.contenidoDeUnidad(u.id)))!.lectura!;
      await abrir(tester, PantallaPaso(unidad: u, paso: PasoUnidad.leer));
      await esperarA(tester, () => find.byType(TarjetaLectura).evaluate().isNotEmpty);
      for (final o in l.oraciones) {
        expect(find.text(o.chino), findsOneWidget);
        expect(find.text(o.traduccion), findsNothing);
      }
      await tocar(tester, find.text(l.oraciones[1].chino));
      expect(find.text(l.oraciones[1].traduccion), findsOneWidget);
      expect(find.text(l.oraciones[1].pinyin), findsOneWidget);
      expect(find.text(l.oraciones[0].traduccion), findsNothing);
      await tocar(tester, find.text('Traducción'));
      expect(find.text(l.oraciones[0].traduccion), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('el párrafo: marca las palabras que usas, no se pierde y se compara sin calificarlo', (tester) async {
      final l = (await tester.runAsync(() => repo.contenidoDeUnidad(401)))!.lectura!;
      final p = l.parrafo!;
      expect(p.usadas(p.palabras.first), {p.palabras.first});
      final guardados = <String>[];
      var siguio = false;
      Widget hoja(String escrito) => Scaffold(
          body: TarjetaParrafo(
              parrafo: p, modelo: l, escrito: escrito, onGuardar: guardados.add, onSiguiente: () => siguio = true));
      await abrir(tester, hoja(''));
      expect(find.text(p.consigna), findsOneWidget);
      expect(find.text(l.chino), findsNothing);
      FilledButton comparar() => tester.widget(find.widgetWithText(FilledButton, 'Comparar con un modelo'));
      expect(comparar().onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'me gusta');
      await tester.pump();
      expect(comparar().onPressed, isNull, reason: 'en letras no cuenta');
      final mio = '我喜欢${p.palabras.first}。';
      await tester.enterText(find.byType(TextField), mio);
      await tester.pump();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('Llevas ${mio.length - 1} de unos 60 caracteres'), findsOneWidget);
      // Salirse a medias guarda lo escrito.
      await tester.pumpWidget(const SizedBox());
      expect(guardados, [mio]);

      await abrir(tester, hoja(mio));
      await tocar(tester, find.text('Comparar con un modelo'));
      expect(find.text(mio), findsOneWidget);
      expect(find.text(l.chino), findsOneWidget);
      expect(find.textContaining('La app no califica párrafos.'), findsOneWidget);
      await tocar(tester, find.text('Siguiente'));
      expect(siguio, isTrue);
      expect(guardados, [mio], reason: 'no cambió');

      // Sin teclado chino, en papel.
      await tester.pumpWidget(const SizedBox());
      await abrir(tester, hoja(''));
      await tocar(tester, find.text('Ya lo escribí en papel'));
      expect(find.text('Ten tu hoja a la mano.'), findsOneWidget);
      expect(find.text(l.chino), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('sin teclado chino: avisa si hay letras, explica cómo ponerlo y deja usar fichas', (tester) async {
      final ronda = (await tester.runAsync(() => repo.oracionesParaTeclear(1)))!;
      final respuestas = <bool>[];
      var conFichas = false;
      await abrir(
          tester,
          Scaffold(
              body: TarjetaTeclado(
                  frase: ronda.single,
                  onContestada: (bien, _, _) => respuestas.add(bien),
                  onSiguiente: () {},
                  onConFichas: () => conFichas = true)));
      await tester.enterText(find.byType(TextField), 'ni hao');
      await tester.pump();
      await tocar(tester, find.text('Comprobar'));
      expect(find.text('Eso está en letras: cambia a tu teclado chino.'), findsOneWidget);
      expect(respuestas, isEmpty);
      await tocar(tester, find.text('¿No tienes teclado chino?'));
      await tester.pump(const Duration(milliseconds: 500));
      await tocar(tester, find.text('Por ahora, con fichas'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(conFichas, isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('lo que fallas vuelve a salir', (tester) async {
      final u = (await tester.runAsync(repo.unidadActual))!;
      final c = (await tester.runAsync(() => repo.contenidoDeUnidad(u.id)))!;
      final normales = armarPaso(PasoUnidad.oir, c, Random(1)).length;
      await abrir(tester, PantallaPaso(unidad: u, paso: PasoUnidad.oir));
      final n = await hastaElFinal(tester, bien: (i) => i != 1); // la primera pregunta, mal
      expect(n, normales + 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('reprobar la prueba no abre nada y se puede repetir', (tester) async {
      final u = (await tester.runAsync(repo.unidadActual))!;
      await abrir(tester, PantallaPaso(unidad: u, paso: PasoUnidad.prueba));
      expect(await hastaElFinal(tester, bien: (i) => i >= 3), preguntasDePrueba);
      expect(find.text('7 de 10'), findsOneWidget);
      expect((await tester.runAsync(repo.unidadActual))!.pasos, 0);
      await tocar(tester, find.text('Repetir la prueba'));
      expect(await hastaElFinal(tester, bien: (i) => i >= 2), preguntasDePrueba);
      expect(find.text('Se abrió la flor'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }, timeout: const Timeout(Duration(minutes: 2)));

    testWidgets('la unidad: sus pasos, sus palabras y su gramática', (tester) async {
      await tester.runAsync(() => repo.terminarPaso(101, PasoUnidad.oir));
      final u = (await tester.runAsync(repo.unidadActual))!;
      await abrir(tester, PantallaUnidad(unidad: u));
      expect(find.text(u.meta), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      final c = (await tester.runAsync(() => repo.contenidoDeUnidad(101)))!;
      for (var i = 0; i < 25; i++) {
        await respirar(tester); // carga las palabras y la gramática, abajo
      }
      await tester.scrollUntilVisible(find.text(c.gramatica.first.estructura), 300, scrollable: find.byType(Scrollable).first);
      await tocar(tester, find.text(c.gramatica.first.estructura));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(VistaGramatica), findsOneWidget);
      expect(find.text(c.gramatica.first.explicacion), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.scrollUntilVisible(find.text(PasoUnidad.palabras.detalleEn(u)), -300, scrollable: find.byType(Scrollable).first);
      await tocar(tester, find.text(PasoUnidad.palabras.detalleEn(u)));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<PantallaPaso>(find.byType(PantallaPaso)).paso, PasoUnidad.palabras);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
