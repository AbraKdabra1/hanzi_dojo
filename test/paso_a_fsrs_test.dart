// De una versión anterior (calendario SM-2) a esta: nadie pierde nada.
//   flutter test test/paso_a_fsrs_test.dart
//
// La base «vieja» es una de verdad con el esquema 7: la de hoy sin las columnas
// de FSRS, con progreso e historial como los guardaba la 2.2.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_frases.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/respaldo.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

Future<BaseDatos> _abrir(String carpeta) => BaseDatos.abrir(carpeta: carpeta, cargarContenido: _leerContenido);

int _s(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

void main() {
  late Directory carpeta;
  final hoy = DateTime.now();
  DateTime hace(int dias) => DateTime(hoy.year, hoy.month, hoy.day - dias, 20);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async => carpeta = await Directory.systemTemp.createTemp('meizi_fsrs'));
  tearDown(() async => carpeta.delete(recursive: true));

  /// progreso.db como lo dejaba la 2.2.
  Future<void> crearVersion7() async {
    final nueva = await _abrir(carpeta.path);
    await nueva.cerrar();
    final db = await databaseFactory.openDatabase(p.join(carpeta.path, 'progreso.db'));
    for (final t in ['progreso', 'progreso_palabras', 'progreso_frases']) {
      await db.execute('ALTER TABLE $t DROP COLUMN estabilidad');
      await db.execute('ALTER TABLE $t DROP COLUMN dificultad');
    }
    await db.execute('DROP TABLE progreso_unidades');
    await db.execute('PRAGMA user_version = 7');

    // 好: con todo su historial (4 repasos en 20 días).
    await db.insert('progreso', {
      'caracter': '好', 'intervalo': 15, 'factor': 2.6, 'aciertos_seguidos': 3, 'veces_visto': 4, //
      'proximo_repaso': _s(hace(-3)), 'primera_vez': _s(hace(20)), 'ultima_vez': _s(hace(12)),
    });
    for (final (i, d) in [20, 19, 18, 12].indexed) {
      await db.insert('historial', {
        'caracter': '好', 'momento': _s(hace(d)), 'calificacion': i == 0 ? 0 : 5, 'errores': 0, //
        'al_reves': 0, 'duracion_ms': 9000, 'fallos': '', 'modo_novato': 1, 'nuevo': i == 0 ? 1 : 0,
        'intervalo': 1,
      });
    }
    // 人: de antes de que hubiera historial.
    await db.insert('progreso', {
      'caracter': '人', 'intervalo': 40, 'factor': 1.9, 'aciertos_seguidos': 5, 'veces_visto': 9, //
      'proximo_repaso': _s(hace(-10)), 'primera_vez': _s(hace(90)), 'ultima_vez': _s(hace(30)),
    });
    await db.insert('progreso_palabras', {
      'palabra': '朋友', 'intervalo': 6, 'factor': 2.5, 'aciertos_seguidos': 2, 'veces_visto': 2, //
      'proximo_repaso': _s(hace(-1)), 'primera_vez': _s(hace(6)), 'ultima_vez': _s(hace(5)),
    });
    await db.insert('ajustes', {'clave': 'racha_prueba', 'valor': 'x'});
    await db.close();
  }

  Future<List<Map<String, Object?>>> tabla(Database db, String nombre) => db.query(nombre, orderBy: 'rowid');

  test('al actualizar: copia previa, memoria calculada y las mismas fechas', () async {
    await crearVersion7();
    final base = await _abrir(carpeta.path);
    final repo = Repositorio(base);
    try {
      final hao = (await repo.caracterPorTexto('好'))!.progreso!;
      // Nada de lo que se ve cambia: fecha, intervalo, racha y veces.
      expect(hao.proximoRepaso, DateTime.fromMillisecondsSinceEpoch(_s(hace(-3)) * 1000));
      expect((hao.intervaloDias, hao.aciertosSeguidos, hao.vecesVisto), (15, 3, 4));
      expect(hao.memoria, isNotNull);

      // Sin historial completo se estima del intervalo.
      final ren = (await repo.caracterPorTexto('人'))!.progreso!;
      expect(ren.memoria!.estabilidad, 40);
      expect(ren.memoria!.dificultad, greaterThan(hao.memoria!.dificultad));

      final amigo = (await repo.palabraPorTexto('朋友'))!.progreso!;
      expect(amigo.memoria!.estabilidad, 6);
      expect((await tabla(base.db, 'historial')).length, 4);
      expect((await base.db.query('ajustes', where: "clave = 'racha_prueba'")).single['valor'], 'x');

      // La copia previa se puede abrir y trae lo de antes.
      final copia = File(p.join(carpeta.path, BaseDatos.archivoAntesFsrs));
      expect(copia.existsSync(), isTrue);
      final datos = Respaldo.leer(await copia.readAsBytes());
      expect(datos.progreso.length, 2);
      expect(datos.progreso.firstWhere((f) => f['caracter'] == '人')['intervalo'], 40);

      // Y se sigue repasando con normalidad.
      final c = (await repo.caracterPorTexto('人'))!;
      await repo.registrarRespuesta(c, Calificacion.medio);
      expect((await repo.caracterPorTexto('人'))!.progreso!.intervaloDias, greaterThan(40));
    } finally {
      await base.cerrar();
    }
  });

  test('abrir otra vez no recalcula ni pisa la copia', () async {
    await crearVersion7();
    var base = await _abrir(carpeta.path);
    final antes = [await tabla(base.db, 'progreso'), await tabla(base.db, 'progreso_palabras')];
    final copia = File(p.join(carpeta.path, BaseDatos.archivoAntesFsrs));
    final bytes = await copia.readAsBytes();
    await base.cerrar();
    base = await _abrir(carpeta.path);
    try {
      expect([await tabla(base.db, 'progreso'), await tabla(base.db, 'progreso_palabras')], antes);
      expect(await copia.readAsBytes(), bytes);
    } finally {
      await base.cerrar();
    }
  });

  test('una instalación nueva no deja ninguna copia', () async {
    final base = await _abrir(carpeta.path);
    await base.cerrar();
    expect(File(p.join(carpeta.path, BaseDatos.archivoAntesFsrs)).existsSync(), isFalse);
  });

  test('un .meizi de una versión anterior se importa entero', () async {
    final base = await _abrir(carpeta.path);
    final repo = Repositorio(base);
    try {
      // Como lo escribía la 2.2: sin estabilidad ni dificultad.
      final viejo = Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode({
        'formato': Respaldo.formato,
        'version': 1,
        'creado': _s(hoy),
        'progreso': [
          {
            'caracter': '好', 'intervalo': 15, 'factor': 2.6, 'aciertos_seguidos': 3, 'veces_visto': 12, //
            'proximo_repaso': _s(hace(-3)), 'primera_vez': _s(hace(60)), 'ultima_vez': _s(hace(12)),
          },
        ],
        'progreso_palabras': [
          {
            'palabra': '朋友', 'intervalo': 6, 'factor': 2.5, 'aciertos_seguidos': 2, 'veces_visto': 2, //
            'proximo_repaso': _s(hace(-1)), 'primera_vez': _s(hace(6)), 'ultima_vez': _s(hace(5)),
          },
        ],
        'progreso_frases': [
          {
            'frase': 1, 'intervalo': 1, 'factor': 2.5, 'aciertos_seguidos': 1, 'veces_visto': 1, //
            'proximo_repaso': _s(hace(0)), 'primera_vez': _s(hace(1)), 'ultima_vez': _s(hace(1)),
          },
        ],
        'historial': <Object>[],
        'ajustes': {'meta_diaria': '30'},
      }))));
      await Respaldo.importar(base, Respaldo.leer(viejo));
      final hao = (await repo.caracterPorTexto('好'))!.progreso!;
      expect((hao.intervaloDias, hao.vecesVisto), (15, 12));
      expect(hao.memoria!.estabilidad, 15);
      expect((await repo.palabraPorTexto('朋友'))!.progreso!.memoria!.estabilidad, 6);
      expect((await repo.frase(1))!.progreso!.memoria, isNotNull);

      // Ida y vuelta con el formato de hoy: la memoria viaja tal cual.
      final otra = Respaldo.leer(await Respaldo.exportar(base.db));
      expect(otra.progreso.single['estabilidad'], hao.memoria!.estabilidad);
      expect(otra.progreso.single['dificultad'], hao.memoria!.dificultad);
    } finally {
      await base.cerrar();
    }
  });
}
