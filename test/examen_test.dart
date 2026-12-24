// Simulacros y examen de ubicación: cómo se arman y cómo se califican.
//   flutter test test/examen_test.dart

import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/datos/examen.dart';
import 'package:hanzi_dojo/datos/practica.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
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
    for (final s in SeccionExamen.values) {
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

  group('simulacro nuevo de HSK 1, con el camino de verdad', () {
    late Directory carpeta;
    late BaseDatos base;
    late List<Palabra> palabras;
    late List<OracionCamino> oraciones;

    setUpAll(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      carpeta = await Directory.systemTemp.createTemp('meizi_examen');
      base = await BaseDatos.abrir(
          carpeta: carpeta.path,
          cargarContenido: () async => ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes()));
      final repo = Repositorio(base);
      palabras = await repo.palabrasDeUnidades(100, 199);
      oraciones = await repo.oracionesDelCamino(1);
    });

    tearDownAll(() async {
      await base.cerrar();
      await carpeta.delete(recursive: true);
    });

    test('40 preguntas en 32 minutos, nada dos veces y una sola respuesta correcta', () {
      expect(Examen.preguntasDe(1), 40);
      expect(Examen.minutosDe(1), 32);
      expect(palabras, hasLength(300));
      final deTexto = {for (final p in palabras) p.palabra: p};
      for (var semilla = 0; semilla < 40; semilla++) {
        final preguntas = Examen.simulacroNuevo(Examen.formatosNuevos[1]!, palabras, oraciones, Random(semilla));
        expect(preguntas, hasLength(40));
        expect(preguntas.map((q) => q.seccion),
            [...List.filled(20, SeccionExamen.escucha), ...List.filled(20, SeccionExamen.lectura)]);
        expect(preguntas.map((q) => q.clave).toSet(), hasLength(40));
        for (final q in preguntas) {
          expect(q.opciones.toSet(), hasLength(q.clase == ClasePregunta.verdad ? 2 : 4), reason: q.chino);
          expect(q.correcta, inInclusiveRange(0, q.opciones.length - 1));
          switch (q.clase) {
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
