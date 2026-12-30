// La tipografía de la app trae todos los caracteres que se muestran: si falta
// uno, el teléfono pone el de otra letra y se nota.
//   flutter test test/tipografia_test.dart
//
// Si falla, hay que volver a recortarla: herramientas_datos/recortar_fuente.py
// (lo hace GitHub: .github/workflows/generar.yml).

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Los caracteres de una fuente TrueType (tabla cmap, formatos 4 y 12).
Set<int> _caracteres(File fuente) {
  final b = ByteData.sublistView(fuente.readAsBytesSync());
  int u16(int i) => b.getUint16(i);
  int u32(int i) => b.getUint32(i);
  var cmap = 0;
  for (var i = 0; i < u16(4); i++) {
    if (u32(12 + 16 * i) == 0x636D6170) cmap = u32(12 + 16 * i + 8); // 'cmap'
  }
  final hay = <int>{};
  for (var i = 0; i < u16(cmap + 2); i++) {
    final t = cmap + u32(cmap + 4 + 8 * i + 4);
    if (u16(t) == 12) {
      for (var g = 0; g < u32(t + 12); g++) {
        for (var c = u32(t + 16 + 12 * g); c <= u32(t + 20 + 12 * g); c++) {
          hay.add(c);
        }
      }
    } else if (u16(t) == 4) {
      final n = u16(t + 6) ~/ 2;
      for (var s = 0; s < n; s++) {
        for (var c = u16(t + 16 + 2 * n + 2 * s); c <= u16(t + 14 + 2 * s) && c < 0xFFFF; c++) {
          hay.add(c);
        }
      }
    }
  }
  return hay;
}

void main() {
  test('trae todos los caracteres de los textos, las palabras y las pantallas', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(p.absolute('assets/db/contenido.db'),
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
    addTearDown(db.close);
    final textos = <String, String>{};
    for (final (tabla, columnas) in [
      ('oraciones', 'chino || quien'),
      ('frases', 'chino'),
      ('guion_frases', 'chino'),
      ('ejemplos', 'chino'),
      ('parrafos', 'chino'),
      ('capitulos', 'titulo || palabras'),
      ('libros', "titulo || coalesce(caracter, '')"),
      ('unidades', "caracter || coalesce(parrafo_palabras, '')"),
      ('palabras', 'palabra'),
    ]) {
      textos[tabla] = [for (final f in await db.rawQuery('SELECT $columnas AS t FROM $tabla')) f['t']].join();
    }
    final hsk = await db.rawQuery('SELECT caracter AS t FROM caracteres WHERE nivel_hsk > 0');
    textos['caracteres'] = [for (final f in hsk) f['t']].join();
    textos['lib/'] = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart')) f.readAsStringSync(),
    ].join();
    for (final peso in ['Regular', 'Medium', 'Bold']) {
      final hay = _caracteres(File('assets/fonts/NotoSansSC-$peso.ttf'));
      expect(hay.length, greaterThan(4000), reason: peso);
      for (final MapEntry(key: de, value: texto) in textos.entries) {
        final faltan = {
          for (final r in texto.runes)
            if (r >= 0x4E00 && r <= 0x9FFF && !hay.contains(r)) String.fromCharCode(r),
        };
        expect(faltan, isEmpty, reason: '$de, en $peso');
      }
    }
  });
}
