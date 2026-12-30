// Las oraciones de ejemplo traen el pinyin por palabras ('wǒ xǐhuan…'); para
// dictarlas hacen falta la sílaba de cada carácter y sus palabras, como en las
// demás tablas. Lo alinea con el mismo código que la app (lib/datos/audio.dart).
//
//   dart herramientas_datos/voz/ejemplos.dart ejemplos.tsv > ej.tsv
//
// Entra: id, chino, pinyin. Sale: id, chino, sílabas (JSON), palabras (JSON).
// Los que no cuadran se dicen aparte y no se graban.
import 'dart:convert';
import 'dart:io';

import 'package:hanzi_dojo/datos/audio.dart';

void main(List<String> args) {
  final silabas = {
    for (final l in File('assets/audio/silabas.txt').readAsLinesSync())
      if (l.trim().isNotEmpty) l.trim(),
  };
  stdout.encoding = utf8;
  stderr.encoding = utf8;
  for (final linea in File(args.single).readAsLinesSync()) {
    final [id, chino, pinyin, ...] = linea.split('\t');
    final runas = chino.runes.toList();
    final porCaracter = Audio.alinearPinyin(chino, pinyin, silabas);
    if (porCaracter == null) {
      stderr.writeln('$id $chino: no cuadra con «$pinyin»');
      continue;
    }
    // El 儿 del erhua, que alinearPinyin deja vacío, se marca «r».
    for (var i = 1; i < runas.length; i++) {
      if (runas[i] == 0x513F && porCaracter[i].isEmpty) porCaracter[i] = 'r';
    }
    stdout.writeln([id, chino, jsonEncode(porCaracter), jsonEncode(_palabras(runas, porCaracter, pinyin, silabas))]
        .join('\t'));
  }
}

/// Una palabra por cada trozo de [pinyin]; si algo no cuadra, hasta ahí.
List<Map<String, String>> _palabras(List<int> runas, List<String> porCaracter, String pinyin, Set<String> silabas) {
  final palabras = <Map<String, String>>[];
  var i = 0;
  for (final trozo in pinyin.split(RegExp(r'[\s，。？！,.?!:;“”"…/]+')).where((t) => t.isNotEmpty)) {
    final n = Audio.silabasDePinyin(trozo, silabas)?.length;
    if (n == null) return palabras;
    while (i < runas.length && !Audio.esHan(runas[i])) {
      i++;
    }
    var fin = i;
    while (fin < runas.length && fin - i < n && Audio.esHan(runas[fin])) {
      fin++;
    }
    if (fin - i < n) return palabras;
    if (fin < runas.length && porCaracter[fin] == 'r') fin++;
    palabras.add({'chino': String.fromCharCodes(runas, i, fin)});
    i = fin;
  }
  return palabras;
}
