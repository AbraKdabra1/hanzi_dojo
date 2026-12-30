// Simulacros y examen de ubicación: cómo se arman y cómo se califican.
//   flutter test test/examen_test.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/examen.dart';
import 'package:hanzi_dojo/datos/practica.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
import 'package:hanzi_dojo/screens/pantalla_examen.dart';
import 'package:hanzi_dojo/screens/pantalla_parte_oral.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/lienzo_libre.dart';
import 'package:hanzi_dojo/widgets/tarjeta_dialogo.dart';
import 'package:hanzi_dojo/widgets/tarjeta_frase.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<Palabra> _palabras(int n, {bool audio = true, int desde = 0}) {
  const consonantes = ['b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', 'h', 'z', 'c', 's'];
  const vocales = ['a', 'o', 'e', 'ai', 'ei', 'ao', 'ou', 'an', 'en', 'ang'];
  return [
    for (var i = desde; i < desde + n; i++)
      Palabra(
        id: i,
        palabra: String.fromCharCode(0x4E00 + i),
        forma: String.fromCharCode(0x4E00 + i),
        pinyin: '',
        pinyinNum: '${consonantes[i % consonantes.length]}${vocales[(i ~/ consonantes.length) % vocales.length]}'
            '${i ~/ (consonantes.length * vocales.length) % 4 + 1}',
        clase: '',
        nivelHsk: 1,
        significadoEs: 'significado $i',
        significadoEn: 'meaning $i',
        audio: audio,
      ),
  ];
}

void main() {
  test('simulacro de antes: 30 preguntas, 10 por sección, sin repetir palabras', () {
    final todas = _palabras(200);
    final conAudio = todas.take(60).toList();
    final preguntas = Examen.simulacro(conAudio, todas, Random(1));
    expect(preguntas.length, 30);
    for (final s in [SeccionExamen.escucha, SeccionExamen.lectura, SeccionExamen.caracteres]) {
      expect(preguntas.where((q) => q.seccion == s).length, 10);
    }
    expect(preguntas.map((q) => q.clave).toSet().length, 30);
    for (final q in preguntas) {
      expect(q.opciones.toSet().length, 4);
      expect(q.opciones[q.correcta], q.clase == ClasePregunta.escritura ? q.chino : q.significado);
    }
    // La escucha solo pregunta palabras con grabación.
    final conGrabacion = conAudio.map((p) => p.palabra).toSet();
    expect(preguntas.where((q) => q.suena).every((q) => conGrabacion.contains(q.chino)), isTrue);
  });

  group('simulacro nuevo, con el camino de verdad', () {
    late Directory carpeta;
    late BaseDatos base;
    late Repositorio repo;

    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      carpeta = await Directory.systemTemp.createTemp('meizi_examen');
      base = await BaseDatos.abrir(
          carpeta: carpeta.path,
          cargarContenido: () async => ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes()));
      repo = Repositorio(base);
      Voz.desactivada = true;
    });

    tearDownAll(() async {
      await base.cerrar();
      await carpeta.delete(recursive: true);
    });

    for (final (nivel, escucha, lectura, escritura, minutos) in [(1, 20, 20, 0, 32), (2, 25, 25, 10, 55), (3, 30, 30, 10, 78), (4, 32, 32, 6, 75), (5, 35, 35, 0, 60), (6, 40, 40, 0, 70)]) {
      test('HSK $nivel: sus preguntas y minutos, nada dos veces y una sola respuesta correcta', () async {
        final palabras = await repo.palabrasDeUnidades(nivel * 100, nivel * 100 + 99);
        final oraciones = await repo.oracionesDelCamino(nivel);
        final textos = await repo.lecturasDelCamino(nivel);
        final aMano = await repo.caracteresAMano(nivel);
        final total = escucha + lectura + escritura;
        expect(Examen.preguntasDe(nivel), total);
        expect(Examen.minutosDe(nivel), minutos);
        final deTexto = {for (final p in palabras) p.palabra: p};
        for (var semilla = 0; semilla < 30; semilla++) {
          final preguntas = Examen.simulacroNuevo(
              Examen.formatosNuevos[nivel]!, palabras, oraciones, Random(semilla), textos: textos, aMano: aMano);
          expect(preguntas, hasLength(total));
          expect(preguntas.map((q) => q.seccion), [
            ...List.filled(escucha, SeccionExamen.escucha),
            ...List.filled(lectura, SeccionExamen.lectura),
            ...List.filled(escritura, SeccionExamen.escritura),
          ]);
          expect(preguntas.map((q) => q.clave).toSet(), hasLength(total));
          for (final q in preguntas) {
            final cuantas = switch (q.clase) {
              ClasePregunta.verdad => 2,
              ClasePregunta.texto => 3,
              ClasePregunta.ordenar || ClasePregunta.trazar => 0,
              _ => 4,
            };
            expect(q.opciones.toSet(), hasLength(cuantas), reason: q.chino);
            if (!q.clase.seEscribe) expect(q.correcta, inInclusiveRange(0, q.opciones.length - 1));
            switch (q.clase) {
              case ClasePregunta.texto:
                final p = [for (final l in textos) ...l.preguntas].firstWhere((p) => q.clave.endsWith(':${p.id}'));
                expect(q.opciones[q.correcta], p.opciones.first);
              case ClasePregunta.ordenar:
                final o = oraciones.firstWhere((o) => q.clave == 'oracion:${o.id}');
                expect(q.armar!.fichas, hasLength(o.palabras.length));
                expect(q.armar!.esCorrecta(o.palabras), isTrue);
                expect(q.armar!.esCorrecta(q.armar!.fichas.sublist(1)), isFalse);
              case ClasePregunta.trazar:
                expect(aMano, contains(q.caracter));
                expect(q.enunciado.replaceFirst(RegExp('（.*?）'), q.caracter), q.chino);
              case ClasePregunta.verdad:
                expect(q.enunciado == q.significado, q.correcta == 0, reason: q.chino);
              case ClasePregunta.hueco:
                expect(q.enunciado.replaceFirst(' ＿＿ ', q.opciones[q.correcta]), q.chino);
                expect(deTexto, contains(q.opciones[q.correcta]));
              case ClasePregunta.escritura:
                expect(q.opciones[q.correcta], q.chino);
              case ClasePregunta.palabra || ClasePregunta.frase:
                expect(q.opciones[q.correcta], q.significado);
            }
            // Lo que suena, si es una palabra, tiene grabación.
            if (q.suena && q.clase == ClasePregunta.palabra) expect(deTexto[q.chino]!.audio, isTrue);
          }
        }
      });
    }

    testWidgets('HSK 2 en pantalla: contestar todo, ordenar, trazar y ver la parte oral', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920); // un teléfono chico
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final medianas = (await tester.runAsync(repo.medianasHsk))!;
      await tester.pumpWidget(DatosApp(repo: repo, child: const MaterialApp(home: PantallaExamen.simulacro(nivel: 2))));
      Future<void> respirar() async {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 60));
      }

      for (var i = 0; i < 200 && find.text('1 / 60').evaluate().isEmpty; i++) {
        await respirar();
      }
      for (var n = 1; n <= 50; n++) {
        expect(find.text('$n / 60'), findsOneWidget);
        await tester.tap(find.text('No lo sé'));
        await tester.pump();
      }
      for (var n = 51; n <= 55; n++) {
        expect(find.text('$n / 60'), findsOneWidget);
        final f = tester.widget<FichasParaOrdenar>(find.byType(FichasParaOrdenar));
        for (var i = 0; i < f.fichas.length; i++) {
          f.onTocar!(i); // en cualquier orden
          await tester.pump();
        }
        await tester.tap(find.text('Siguiente'));
        await tester.pump();
      }
      for (var n = 56; n <= 60; n++) {
        expect(find.text('$n / 60'), findsOneWidget);
        final q = tester.widget<ParaEscribir>(find.byType(ParaEscribir)).pregunta.caracter;
        final trazos = jsonDecode(medianas.firstWhere((m) => m.$1 == q).$2) as List;
        final lienzo = tester.widget<LienzoLibre>(find.byType(LienzoLibre)).trazos;
        for (final t in trazos.cast<List>()) {
          for (final (i, x) in t.cast<List>().indexed) {
            final punto = Offset((x[0] as num) / 5, 200 - (x[1] as num) / 5);
            i == 0 ? lienzo.empezar(punto) : lienzo.agregar(punto);
          }
        }
        await tester.pump();
        await tester.tap(find.text('Siguiente'));
        for (var i = 0; i < 600 && find.text('$n / 60').evaluate().isNotEmpty; i++) {
          await respirar();
        }
      }
      // Los cinco trazados cuentan; los ordenados al azar, casi nunca.
      expect(find.text('Escritura'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^([5-9]|10) / 10$')), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Parte oral'), 600, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.tap(find.text('Parte oral'));
      for (var i = 0; i < 60 && find.byType(TarjetaDecir).evaluate().isEmpty; i++) {
        await respirar();
      }
      expect(tester.widget<TarjetaDecir>(find.byType(TarjetaDecir)).dialogo, hasLength(PantallaParteOral.cuantas));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  });

  test('ubicación: 3 de lectura y 2 de escucha por nivel', () {
    final todas = _palabras(80);
    final preguntas = Examen.ubicacion(todas.take(20).toList(), todas, Random(2));
    expect(preguntas.length, Examen.preguntasUbicacion);
    expect(preguntas.where((q) => q.seccion == SeccionExamen.lectura).length, 3);
    expect(preguntas.where((q) => q.seccion == SeccionExamen.escucha).length, 2);
  });

  test('nivel sugerido: el primero que no pasaste', () {
    expect(Examen.nivelSugerido([2]), 1);
    expect(Examen.nivelSugerido([5, 4, 1]), 3);
    expect(Examen.nivelSugerido([5, 5, 5, 4, 5, 5, 5]), 7); // pasó todos
    expect(Examen.nivelSugerido([5, 5, 5, 5, 5, 5, 3]), 7);
  });

  test('calificación de 0 a 100', () {
    expect(Examen.calificacion(18, 30), 60);
    expect(Examen.calificacion(0, 30), 0);
    expect(Examen.calificacion(30, 30), 100);
    expect(Examen.calificacion(0, 0), 0);
  });
}
