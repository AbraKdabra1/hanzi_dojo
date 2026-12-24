// La app en calma: vigila que el ruido visual no regrese.
//   · Sin emojis en la app ni en sus notificaciones (los símbolos son
//     caracteres: widgets/simbolo.dart).
//   · Todos los colores salen del tema (lib/tema.dart), no de cada pantalla.
//   · Los caracteres que se usan como símbolo existen en la fuente recortada;
//     si no, se vería un cuadrito vacío.
//   · Cada logro tiene su propio sello, de un solo carácter.
//   flutter test test/calma_test.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/logros.dart';

/// Emojis y dibujitos de texto (✓, ✨, ↺…). No entran los signos que sí son
/// texto: «·», «→», «›», las comillas ni los tonos del pinyin.
final _emoji = RegExp(
  '[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{231A}-\u{23FF}\u{21A9}-\u{21BB}\u{FE0F}\u{20E3}]',
  unicode: true,
);

final _colorSuelto = RegExp(r'\bColor\((0x)|\bColor\.from|\bColors\.(?!transparent\b)\w+');

final _hanzi = RegExp('[\u{3400}-\u{9FFF}]', unicode: true);

/// El código sin sus comentarios: línea por línea, para poder decir dónde.
List<String> _codigo(File archivo) => [
      for (final linea in archivo.readAsLinesSync())
        if (linea.trimLeft().startsWith('//')) '' else linea.replaceFirst(RegExp(r'\s//\s.*$'), ''),
    ];

Iterable<File> _dart(String carpeta) => Directory(carpeta)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

/// Dónde aparece [patron]: «archivo:línea  texto».
List<String> _buscar(Iterable<File> archivos, RegExp patron) => [
      for (final archivo in archivos)
        for (final (i, linea) in _codigo(archivo).indexed)
          if (patron.hasMatch(linea)) '${archivo.path}:${i + 1}  ${linea.trim()}',
    ];

/// Los caracteres que tiene una fuente TrueType (su tabla cmap, formatos 4 y
/// 12, que son los que usan las fuentes de la app).
Set<int> _caracteresDe(String ruta) {
  final d = ByteData.sublistView(File(ruta).readAsBytesSync());
  var cmap = -1;
  for (var i = 0; i < d.getUint16(4); i++) {
    final entrada = 12 + i * 16;
    if (d.getUint32(entrada) == 0x636D6170) cmap = d.getUint32(entrada + 8); // 'cmap'
  }
  expect(cmap, isNot(-1), reason: '$ruta no tiene tabla cmap');
  final codigos = <int>{};
  for (var i = 0; i < d.getUint16(cmap + 2); i++) {
    final t = cmap + d.getUint32(cmap + 4 + i * 8 + 4);
    switch (d.getUint16(t)) {
      case 12:
        for (var g = 0; g < d.getUint32(t + 12); g++) {
          final grupo = t + 16 + g * 12;
          for (var c = d.getUint32(grupo); c <= d.getUint32(grupo + 4); c++) {
            codigos.add(c);
          }
        }
      case 4:
        final tramos = d.getUint16(t + 6) ~/ 2;
        final fines = t + 14, inicios = fines + tramos * 2 + 2;
        final deltas = inicios + tramos * 2, saltos = deltas + tramos * 2;
        for (var s = 0; s < tramos; s++) {
          final fin = d.getUint16(fines + s * 2), inicio = d.getUint16(inicios + s * 2);
          final delta = d.getUint16(deltas + s * 2), salto = d.getUint16(saltos + s * 2);
          for (var c = inicio; c <= fin && c != 0xFFFF; c++) {
            final glifo = salto == 0
                ? (c + delta) & 0xFFFF
                : d.getUint16(saltos + s * 2 + salto + (c - inicio) * 2);
            if (glifo != 0) codigos.add(c);
          }
        }
    }
  }
  return codigos;
}

void main() {
  test('ninguna pantalla muestra emojis', () {
    expect(_buscar(_dart('lib'), _emoji), isEmpty,
        reason: 'Usa un carácter (widgets/simbolo.dart) o un ícono de Material');
  });

  test('las notificaciones tampoco', () {
    final nativos = [
      for (final carpeta in ['android/app/src/main/kotlin', 'ios/Runner'])
        if (Directory(carpeta).existsSync())
          ...Directory(carpeta)
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.kt') || f.path.endsWith('.swift')),
    ];
    expect(_buscar(nativos, _emoji), isEmpty);
  });

  test('las pantallas y los widgets toman sus colores del tema', () {
    expect(_buscar([..._dart('lib/screens'), ..._dart('lib/widgets')], _colorSuelto), isEmpty,
        reason: 'Agrega el color a ColoresTinta (lib/tema.dart), con su versión clara y oscura');
  });

  test('la fuente tiene todos los caracteres escritos en las pantallas', () {
    // Solo los que tienen los tres gruesos.
    final fuente = [
      for (final peso in ['Regular', 'Medium', 'Bold']) _caracteresDe('assets/fonts/NotoSansSC-$peso.ttf'),
    ].reduce((a, b) => a.intersection(b));
    expect(fuente.length, greaterThan(3000)); // se leyó bien
    final faltan = <String>{
      for (final archivo in [..._dart('lib/screens'), ..._dart('lib/widgets'), File('lib/datos/logros.dart')])
        for (final linea in _codigo(archivo))
          for (final m in _hanzi.allMatches(linea))
            if (!fuente.contains(m[0]!.runes.single)) '${m[0]} (${archivo.path})',
    };
    expect(faltan, isEmpty);
  });

  test('cada logro tiene su propio sello, de un carácter', () {
    final sellos = [for (final l in Logros.todos) l.sello];
    for (final sello in sellos) {
      expect(sello.runes.length, 1, reason: sello);
      expect(_hanzi.hasMatch(sello), isTrue, reason: sello);
    }
    expect(sellos.toSet().length, sellos.length, reason: 'Hay sellos repetidos: $sellos');
  });
}
