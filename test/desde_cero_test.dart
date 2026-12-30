// «Chino desde cero»: qué lecciones se guardan como terminadas, la pregunta
// de la primera vez (empezar desde cero u omitir), qué toca en el
// inicio mientras lo cursas y al terminar, y que cada lección se recorre
// completa (en pantalla chica y sin errores), con sonidos que la app sí trae:
// todo carácter que se ve en una tarjeta suena con las grabaciones, en su tono.
// La bandera de la barra abre el reporte con la lección y el paso ya puestos.
//   flutter test test/desde_cero_test.dart

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/desde_cero.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/helpers/actualizaciones.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/screens/pantalla_desde_cero.dart';
import 'package:hanzi_dojo/screens/pantalla_inicio.dart';
import 'package:hanzi_dojo/screens/pantalla_paso.dart';
import 'package:hanzi_dojo/screens/pantalla_reporte.dart';
import 'package:hanzi_dojo/widgets/boton_continuar.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/lienzo_escritura.dart';
import 'package:hanzi_dojo/widgets/piezas_desde_cero.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

void main() {
  late Directory carpeta;
  late BaseDatos base;
  late Repositorio repo;
  final silabas = File('assets/audio/silabas.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
  final palabras = File('assets/audio/palabras.txt').readAsLinesSync().where((l) => l.isNotEmpty).toSet();
  final lecturas = Audio.leerLecturas(File('assets/audio/lecturas.txt').readAsStringSync());

  /// [escrito] suena entero con las grabaciones (aunque el teléfono no tenga
  /// voz china, como los Huawei) y cada sílaba en su tono (吗 no suena mā).
  /// Igual que piezas_desde_cero.dart: sin una sílaba por carácter ('xièxie'),
  /// sin pinyin.
  void suenaGrabado(String escrito, List<String> pinyin) {
    final texto = formaCompleta[escrito] ?? escrito;
    final conPinyin = pinyin.length == texto.runes.length;
    final plan = Audio.planDeLectura(texto,
        pinyin: conPinyin ? pinyin : null, palabras: palabras, silabas: silabas, lecturas: lecturas);
    expect(plan.completo, isTrue, reason: '$escrito (${pinyin.join(' ')}) no tiene grabación');
    expect(plan.grabaciones, lessThanOrEqualTo(2), reason: escrito);
    if (!conPinyin) return;
    for (final c in plan.clips.where((c) => c.ruta.contains('/silabas/'))) {
      final clave = Audio.claveSilaba(pinyin[c.inicio])!;
      expect(c.ruta, endsWith('${clave[clave.length - 1]}.opus'), reason: '$escrito: ${pinyin[c.inicio]} suena como $c');
    }
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Voz.desactivada = true;
    Sensaciones.desactivadas = true;
  });

  setUp(() async {
    carpeta = await Directory.systemTemp.createTemp('meizi_desde_cero');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
  });

  tearDown(() async {
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  test('las lecciones terminadas se guardan sin repetirse', () async {
    expect(await repo.leccionesTerminadas(), isEmpty);
    await repo.terminarLeccion(2);
    await repo.terminarLeccion(0);
    await repo.terminarLeccion(2);
    expect(await repo.leccionesTerminadas(), {0, 2});
    expect(await base.leerAjuste('desde_cero'), '0,2');
  });

  Future<void> terminarTodas() async {
    for (var i = 0; i < DesdeCeroRepositorio.totalLecciones; i++) {
      await repo.terminarLeccion(i);
    }
  }

  test('empezar desde cero: las lecciones son lo que toca hasta terminar las seis', () async {
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.sinElegir);
    await repo.elegirDesdeCero(true);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.enCurso);
    expect(RutaDesdeCero.enCurso.enCamino, isTrue);

    await repo.terminarLeccion(0);
    expect(await repo.cerrarDesdeCero(), isFalse);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.enCurso);

    await terminarTodas();
    expect(await repo.cerrarDesdeCero(), isTrue);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.terminada);
    expect(await repo.cerrarDesdeCero(), isFalse); // el festejo, una vez
    expect(RutaDesdeCero.terminada.enCamino, isFalse);
  });

  test('omitirlo, aunque luego termines las lecciones', () async {
    await repo.elegirDesdeCero(false);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.omitida);
    await terminarTodas();
    expect(await repo.cerrarDesdeCero(), isFalse);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.omitida);
    expect(RutaDesdeCero.omitida.enCamino, isFalse);
  });

  test('a quien ya estudia (venía de una versión anterior) no se le pregunta', () async {
    final lote = base.db.batch();
    for (var i = 0; i < DesdeCeroRepositorio.repasosParaOcultar; i++) {
      lote.insert('historial', {
        'caracter': '好',
        'momento': 1790000000 + i,
        'duracion_ms': 3000,
        'calificacion': 3,
        'errores': 0,
        'al_reves': 0,
        'modo_novato': 1,
        'nuevo': 0,
        'intervalo': 1,
      });
    }
    await lote.commit(noResult: true);
    expect(await repo.rutaDesdeCero(), RutaDesdeCero.omitida);
    expect(await base.leerAjuste('desde_cero_ruta'), 'no');
  });

  test('seis lecciones, todas con varios pasos', () {
    final lecciones = leccionesDesdeCero();
    expect(lecciones, hasLength(DesdeCeroRepositorio.totalLecciones));
    for (final l in lecciones) {
      expect(l.pasos.length, inInclusiveRange(4, 6), reason: l.titulo);
    }
  });

  Future<void> mostrar(WidgetTester tester, Widget pantalla, {double alto = 640}) async {
    // Un teléfono chico (360 × 640 dp): nada debe salirse.
    tester.view.physicalSize = Size(1080, alto * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async => null);
    await tester.pumpWidget(DatosApp(repo: repo, child: MaterialApp(home: pantalla)));
    await esperar(tester);
  }

  for (var indice = 0; indice < DesdeCeroRepositorio.totalLecciones; indice++) {
    testWidgets('la lección ${indice + 1} se recorre completa y queda terminada', (tester) async {
      await mostrar(tester, PantallaLeccion(indice: indice));
      final total = leccionesDesdeCero()[indice].pasos.length;
      for (var paso = 0; paso < total; paso++) {
        expect(find.text('Paso ${paso + 1} de $total'), findsOneWidget);
        // Los sonidos que se tocan en este paso existen.
        for (final t in tester.widgetList<TablaSonidos>(find.byType(TablaSonidos))) {
          for (final s in t.sonidos) {
            expect(silabas, contains(s.silaba), reason: s.letras);
          }
        }
        for (final a in tester.widgetList<AdivinaSonido>(find.byType(AdivinaSonido))) {
          for (final s in a.grupos.expand((g) => g)) {
            expect(silabas, contains(s));
          }
        }
        if (find.byType(AdivinaTono).evaluate().isNotEmpty) {
          for (final b in AdivinaTono.bases) {
            for (var t = 1; t <= 4; t++) {
              expect(silabas, contains('$b$t'));
            }
          }
        }
        // Lo que se ve en las tarjetas suena al tocarlo.
        for (final f in tester.widgetList<FichaHanzi>(find.byType(FichaHanzi))) {
          suenaGrabado(f.texto, f.audio ?? f.pinyin.split(RegExp(r'\s+')));
        }
        for (final s in tester.widgetList<SumaHanzi>(find.byType(SumaHanzi))) {
          for (final (parte, _, pinyin) in s.partes) {
            suenaGrabado(parte, pinyin.split(RegExp(r'\s+')));
          }
          suenaGrabado(s.resultado.$1, s.resultado.$2.split(RegExp(r'\s+')));
        }
        for (final t in tester.widgetList<TablaReglas>(find.byType(TablaReglas))) {
          for (final (ejemplo, pinyin, _, _) in t.filas) {
            suenaGrabado(ejemplo, pinyin.split(RegExp(r'\s+')));
          }
        }
        final aEscribir = [
          for (final o in tester.widgetList<OrdenHanzi>(find.byType(OrdenHanzi))) o.caracter,
          for (final e in tester.widgetList<EscribirHanzi>(find.byType(EscribirHanzi))) e.caracter,
        ];
        for (final c in aEscribir) {
          final car = await tester.runAsync(() => repo.caracterConTrazos(c));
          suenaGrabado(c, [car!.pinyin]);
        }
        // Los caracteres para escribir traen sus trazos.
        for (final l in tester.widgetList<LienzoEscritura>(find.byType(LienzoEscritura))) {
          expect(l.medianas, isNotEmpty, reason: l.caracter);
        }
        await tester.tap(find.text(paso == total - 1 ? 'Terminar' : 'Siguiente'));
        await esperar(tester);
      }
      expect(await tester.runAsync(repo.leccionesTerminadas), {indice});
      await tester.pump(const Duration(seconds: 3)); // vencen los temporizadores de las animaciones
    });
  }

  testWidgets('la bandera de la lección abre el reporte con la lección y el paso', (tester) async {
    await mostrar(tester, const PantallaLeccion(indice: 1));
    await tester.tap(find.text('Siguiente'));
    await esperar(tester);
    await tester.tap(find.byTooltip('Reportar un error'));
    await esperar(tester);
    final l = leccionesDesdeCero()[1];
    expect(tester.widget<PantallaReporte>(find.byType(PantallaReporte)).donde,
        'Chino desde cero · lección 2 «${l.titulo}» · paso 2: ${l.pasos[1].titulo}');
    await tester.pump(const Duration(seconds: 3));
  });

  /// El inicio hace muchas consultas (y pasa de pantalla en pantalla).
  /// Con [hasta], sigue esperando a que se cumpla: en una computadora ocupada,
  /// las consultas tardan más.
  Future<void> esperarInicio(WidgetTester tester, {bool Function()? hasta}) async {
    for (var i = 0; i < 12 || (i < 200 && hasta != null && !hasta()); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox()); // apaga los relojes del inicio
    await tester.pump(const Duration(seconds: 5));
  }

  String continuar(WidgetTester tester) => tester.widget<BotonContinuar>(find.byType(BotonContinuar)).detalle;

  bool dice(WidgetTester tester, String detalle) =>
      find.byType(BotonContinuar).evaluate().isNotEmpty && continuar(tester) == detalle;

  testWidgets('tras el tutorial pregunta; desde cero, «Continuar» son las lecciones', (tester) async {
    await tester.runAsync(repo.marcarTutorialVisto);
    await mostrar(tester, const PantallaInicio(), alto: 800);
    await esperarInicio(tester, hasta: () => find.text('¿Nunca has estudiado chino?').evaluate().isNotEmpty);
    expect(find.text('¿Nunca has estudiado chino?'), findsOneWidget);

    await tester.tap(find.text('Empezar desde cero'));
    await esperarInicio(tester, hasta: () => dice(tester, 'Chino desde cero, lección 1'));
    expect(await tester.runAsync(repo.rutaDesdeCero), RutaDesdeCero.enCurso);
    expect(continuar(tester), 'Chino desde cero, lección 1');
    await tester.tap(find.text('Continuar'));
    await esperarInicio(tester);
    expect(tester.widget<PantallaLeccion>(find.byType(PantallaLeccion)).indice, 0);
    await cerrar(tester);
  });

  testWidgets('omitir la pregunta: «Continuar» va a la primera unidad y las lecciones siguen ahí', (tester) async {
    await tester.runAsync(repo.marcarTutorialVisto);
    await mostrar(tester, const PantallaInicio(), alto: 800);
    await esperarInicio(tester, hasta: () => find.text('Omitir').evaluate().isNotEmpty);
    await tester.tap(find.text('Omitir'));
    await esperarInicio(tester, hasta: () => dice(tester, 'Unidad 1: Oír'));
    expect(await tester.runAsync(repo.rutaDesdeCero), RutaDesdeCero.omitida);
    expect(continuar(tester), 'Unidad 1: Oír');
    await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
    await esperarInicio(tester);
    expect(find.text('Chino desde cero'), findsOneWidget);
    await tester.tap(find.text(leccionesDesdeCero().first.titulo));
    await esperarInicio(tester);
    expect(find.byType(PantallaLeccion), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('al terminar las seis, el inicio lo festeja y ofrece la primera unidad', (tester) async {
    await tester.runAsync(() async {
      await repo.marcarTutorialVisto();
      await repo.guardarAvisarVersiones(false); // sin la pregunta de versiones nuevas
      await repo.elegirDesdeCero(true);
      await terminarTodas();
    });
    await mostrar(tester, const PantallaInicio(), alto: 800);
    await esperarInicio(tester, hasta: () => find.text('¡Terminaste «Chino desde cero»!').evaluate().isNotEmpty);
    expect(find.text('¡Terminaste «Chino desde cero»!'), findsOneWidget);
    expect(await tester.runAsync(repo.rutaDesdeCero), RutaDesdeCero.terminada);
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar').last);
    await esperarInicio(tester);
    expect(tester.widget<PantallaPaso>(find.byType(PantallaPaso)).unidad.id, 101);
    await cerrar(tester);
  });

  testWidgets('¿qué tono oíste? cuenta los aciertos y sigue', (tester) async {
    await mostrar(tester, Scaffold(body: Center(child: AdivinaTono(azar: math.Random(7)))));
    expect(find.text('Toca «Escuchar» y elige.'), findsOneWidget);
    // Se elige la primera de las cuatro opciones (sea o no la correcta).
    final opciones = find.descendant(of: find.byType(Wrap), matching: find.byType(Text));
    await tester.tap(opciones.first);
    await tester.pump();
    expect(find.textContaining(' de 1'), findsOneWidget);
    await tester.tap(find.text('Otra'));
    await tester.pump();
    expect(find.text('Toca «Escuchar» y elige.'), findsOneWidget);
  });
}

/// Las consultas a la base (los trazos) son asíncronas de verdad.
Future<void> esperar(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}
