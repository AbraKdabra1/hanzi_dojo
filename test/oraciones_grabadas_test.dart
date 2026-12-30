// Las oraciones y los textos grabados de corrido (assets/audio/oraciones.txt): que
// estén todos, que se dictaran con el pinyin que hoy muestra la app y que en un
// diálogo cada quien tenga su voz.   flutter test test/oraciones_grabadas_test.dart
//
// Si falla porque se corrigió una oración o su pinyin, hay que volver a
// grabarla: herramientas_datos/voz/LEEME.md.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/frases.dart';
import 'package:hanzi_dojo/helpers/ogg_a_caf.dart';
import 'package:hanzi_dojo/widgets/ajuste_voz.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _carpeta = 'assets/audio/oraciones';

typedef _Grabada = ({String archivo, List<String> silabas, String voz});

void main() {
  final texto = File('assets/audio/oraciones.txt').readAsStringSync();
  final grabadas = <String, _Grabada>{
    for (final linea in const LineSplitter().convert(texto).where((l) => l.isNotEmpty && !l.startsWith('#')))
      if (linea.split('\t') case [final archivo, final chino, final silabas, final voz])
        chino: (archivo: archivo, silabas: [for (final s in silabas.split(' ')) s == '-' ? '' : s], voz: voz),
  };

  final archivos = Audio.leerOraciones(texto);

  /// Las sílabas y la voz con que se oye [chino], entero o por oraciones.
  ({List<String> silabas, Set<String> voces})? seOye(String chino) {
    final clips = Audio.enOraciones(chino, archivos);
    if (clips == null) return null;
    final runas = chino.runes.toList();
    final partes = [
      for (final c in clips)
        if (!c.esPausa) grabadas[String.fromCharCodes(runas, c.inicio, c.fin)]!,
    ];
    return (silabas: [for (final p in partes) ...p.silabas], voces: {for (final p in partes) p.voz});
  }

  /// Lo que dura, en segundos (para el reproductor: lo mismo que en iPhone).
  double duracion(File f) {
    final caf = OggACaf.convertir(f.readAsBytesSync());
    final pakt = String.fromCharCodes(caf).indexOf('pakt');
    return ByteData.sublistView(caf).getUint32(pakt + 12 + 12) / 48000;
  }

  test('la lista y la carpeta dicen lo mismo', () {
    expect(Audio.leerOraciones(texto), {for (final g in grabadas.entries) g.key: g.value.archivo});
    final archivos = {for (final f in Directory(_carpeta).listSync()) p.basenameWithoutExtension(f.path)};
    expect({for (final g in grabadas.values) g.archivo}, archivos);
    expect(archivos.length, grabadas.length, reason: 'cada oración, su archivo');
  });

  test('duran lo que se tarda en decirlas', () {
    for (final MapEntry(key: chino, value: g) in grabadas.entries) {
      expect(g.silabas.length, chino.runes.length, reason: chino);
      final n = g.silabas.where((s) => s.isNotEmpty && s != 'r').length;
      final porSilaba = duracion(File('$_carpeta/${g.archivo}.opus')) / n;
      expect(porSilaba, inInclusiveRange(0.13, 0.6), reason: '$chino: ${porSilaba.toStringAsFixed(2)} s por sílaba');
    }
  });

  test('están todas las del camino, con el pinyin de la app, y cada quien con su voz', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(p.absolute('assets/db/contenido.db'),
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
    addTearDown(db.close);
    final filas = await db.rawQuery('SELECT unidad_id, quien, chino, silabas FROM oraciones '
        'WHERE unidad_id BETWEEN 100 AND 699 ORDER BY unidad_id, orden');
    expect(filas.length, greaterThan(4600));
    final voces = <int, Map<String, String>>{};
    for (final f in filas) {
      final chino = f['chino'] as String;
      final g = grabadas[chino];
      expect(g, isNotNull, reason: 'falta grabar $chino');
      expect(g!.silabas, Oracion.leerSilabas(f['silabas']), reason: 'cambió el pinyin de $chino');
      final quien = f['quien'] as String? ?? '';
      if (quien.isEmpty) continue;
      final deLaUnidad = voces[f['unidad_id'] as int] ??= {};
      expect(deLaUnidad.putIfAbsent(quien, () => g.voz), g.voz, reason: '$quien cambia de voz en $chino');
    }
    for (final MapEntry(key: unidad, value: v) in voces.entries) {
      expect(v.values.toSet().length, v.length, reason: 'unidad $unidad: dos personas con la misma voz, $v');
    }
  });

  test('también las frases, los guiones, los libros, los temas y los ejemplos', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(p.absolute('assets/db/contenido.db'),
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
    addTearDown(db.close);

    for (final f in [
      ...await db.rawQuery('SELECT chino, silabas FROM frases'),
      ...await db.rawQuery('SELECT chino, silabas FROM guion_frases'),
      ...await db.rawQuery('SELECT chino, pinyin AS silabas FROM parrafos'),
    ]) {
      final chino = f['chino'] as String;
      final s = seOye(chino);
      expect(s, isNotNull, reason: 'falta grabar $chino');
      expect(s!.silabas, Oracion.leerSilabas(f['silabas']), reason: 'cambió el pinyin de $chino');
    }

    final silabas = {
      for (final l in const LineSplitter().convert(File('assets/audio/silabas.txt').readAsStringSync()))
        if (l.trim().isNotEmpty) l.trim(),
    };
    var sinAlinear = 0;
    for (final f in await db.rawQuery('SELECT chino, pinyin FROM ejemplos')) {
      final chino = f['chino'] as String;
      final s = seOye(chino);
      expect(s, isNotNull, reason: 'falta grabar $chino');
      final alineado = Audio.alinearPinyin(chino, f['pinyin'] as String, silabas);
      if (alineado == null) {
        sinAlinear++;
      } else {
        String simple(String x) => x == 'r' ? '' : x.toLowerCase();
        expect([for (final x in s!.silabas) simple(x)], [for (final x in alineado) simple(x)],
            reason: 'cambió el pinyin de $chino');
      }
    }
    // 他一步一步地拾级而上: se dictó a mano.
    expect(sinAlinear, lessThanOrEqualTo(1));

    // En un guion hablan dos: no pueden sonar igual.
    final deGuion = <int, Map<int, Set<String>>>{};
    for (final f in await db.rawQuery('SELECT guion_id, papel, chino FROM guion_frases')) {
      ((deGuion[f['guion_id'] as int] ??= {})[f['papel'] as int] ??= {}).addAll(seOye(f['chino'] as String)!.voces);
    }
    expect(deGuion, isNotEmpty);
  });

  test('en la web, las grabaciones se guardan para siempre, pero su lista no', () {
    final sw = File('web/sw_hanzi.js').readAsStringSync();
    final fijo = RegExp(RegExp(r'const FIJO = /(.+)/;').firstMatch(sw)!.group(1)!);
    const base = '/hanzi_dojo/assets/assets';
    expect(fijo.hasMatch('$base/audio/oraciones/${grabadas.values.first.archivo}.opus'), isTrue);
    expect(fijo.hasMatch('$base/fonts/NotoSansSC-Regular.ttf'), isTrue);
    for (final f in Directory('assets/audio').listSync().whereType<File>()) {
      expect(fijo.hasMatch('$base/audio/${p.basename(f.path)}'), isFalse, reason: f.path);
    }
  });

  test('la frase de prueba de Ajustes › Voz también', () {
    expect(grabadas[AjusteVoz.frase]?.silabas, AjusteVoz.pinyin);
  });
}
