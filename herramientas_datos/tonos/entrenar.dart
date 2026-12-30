// ─────────────────────────────────────────────────────────────────────────────
// entrenar.dart — Aprende cómo es la curva de cada tono y guarda la de cada
// grabación
//
// Lee el sonido que dejó decodificar.py (pcm.bin y pcm.tsv), saca la curva de
// cada sílaba y de cada palabra de una o dos sílabas con el MISMO código que usa
// la app (lib/helpers/tono_voz.dart) y escribe:
//
//   lib/datos/modelo_tonos.dart                 cómo es cada tono (discriminante
//                                               lineal; lo usa juez_tono.dart)
//   herramientas_datos/fuentes/curvas_tono.tsv  la curva de cada grabación, que
//                                               construir_db.py mete en la base
//
// Para que sirva con quien está aprendiendo, y no solo con locutoras, cada
// curva se usa también con la mitad y con tres cuartos de su rango.
//
// Al final dice cuánto acierta, siempre con sílabas que no usó para aprender:
//   · tal cual;
//   · como hablaría un hombre (más grave y más lento), con ruido de fondo y con
//     menos rango.
//
//   dart run herramientas_datos/tonos/entrenar.dart <carpeta de decodificar.py>
//
// En <carpeta>/palabras.tsv: palabra <tab> pinyin con número, de contenido.db.
// ─────────────────────────────────────────────────────────────────────────────

// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:hanzi_dojo/helpers/tono_voz.dart';

/// Una grabación con los tonos que se oyen en ella.
class _Muestra {
  _Muestra(this.ruta, this.tonos, this.grupo, this.curva, this.dificil);
  final String ruta;
  final String tonos;

  /// 0 a 4: en qué quinta parte queda para medir (las cuatro de una misma
  /// sílaba, ma1 a ma4, siempre juntas).
  final int grupo;
  final List<double> curva;

  /// La misma, como la diría una voz grave con ruido de fondo.
  final List<double>? dificil;
}

Future<void> main(List<String> args) async {
  final carpeta = args.first;
  final lineas = File('$carpeta/pcm.tsv').readAsLinesSync();
  final pinyin = {
    for (final l in File('$carpeta/palabras.tsv').readAsLinesSync()) l.split('\t')[0]: l.split('\t')[1],
  };
  const hilos = 6;
  final muestras = (await Future.wait([
    for (var k = 0; k < hilos; k++) Isolate.run(() => _medir(carpeta, lineas, pinyin, k, hilos)),
  ]))
      .expand((l) => l)
      .toList()
    ..sort((a, b) => a.ruta.compareTo(b.ruta));

  final salida = StringBuffer('''
// Generado por herramientas_datos/tonos/entrenar.dart: no se edita a mano.
//
// Cómo es la curva de cada tono (una sílaba) y de cada pareja de tonos (dos),
// según las grabaciones nativas que trae la app. Por cada uno, cuánto pesa cada
// punto de la curva y, al final, un número fijo. 5 = tono neutro. 3.º + 3.º
// no está porque se dice 2.º + 3.º. Lo usa helpers/juez_tono.dart.
// ignore_for_file: lines_longer_than_80_chars
''');
  final modelos = <int, Map<String, List<double>>>{};
  for (final (n, nombre) in [(1, 'kModeloUnaSilaba'), (2, 'kModeloDosSilabas')]) {
    final datos = [for (final m in muestras) if (m.tonos.length == n) m];
    _evaluar(datos, n);
    final modelo = modelos[n] = _aprender(datos);
    salida.writeln('\nconst Map<String, List<double>> $nombre = {');
    for (final t in modelo.keys.toList()..sort()) {
      salida.writeln("  '$t': [${modelo[t]!.map((v) => v.toStringAsFixed(3)).join(', ')}],");
    }
    salida.writeln('};');
  }
  File('lib/datos/modelo_tonos.dart').writeAsStringSync(salida.toString());

  // Solo sirven de ejemplo las palabras cuya grabación se parece al tono que
  // dice su pinyin: con las demás, el dibujo confundiría.
  final curvas = StringBuffer('# Generado por herramientas_datos/tonos/entrenar.dart. grabación<tab>curva '
      '(20 puntos; un byte en hexadecimal cada uno: décimas de semitono + 128)\n');
  var fuera = 0;
  for (final m in muestras) {
    if (!m.ruta.startsWith('palabras/')) continue;
    final p = _probabilidades(modelos[m.tonos.length]!, m.curva);
    if (p[m.tonos]! < 0.5) {
      fuera++;
      continue;
    }
    final hex = CurvaTono(m.curva).aBytes().map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    curvas.writeln('${m.ruta}\t$hex');
  }
  File('herramientas_datos/fuentes/curvas_tono.tsv').writeAsStringSync(curvas.toString());
  print('palabras fuera por no parecerse a su tono: $fuera');
}

List<_Muestra> _medir(String carpeta, List<String> lineas, Map<String, String> pinyin, int parte, int de) {
  final pcm = File('$carpeta/pcm.bin').openSync();
  final azar = Random(7 + parte);
  final salida = <_Muestra>[];
  for (var i = parte; i < lineas.length; i += de) {
    final [ruta, desde, cuantas] = lineas[i].split('\t');
    final (tonos, base) = _tonosDe(ruta, pinyin);
    if (tonos == null) continue;
    pcm.setPositionSync(int.parse(desde));
    final m = Int16List.view(Uint8List.fromList(pcm.readSync(int.parse(cuantas) * 2)).buffer);
    final (curva, _) = CurvaTono.de(VozGrabada(m, 16000));
    if (curva == null) continue;
    final (dificil, _) = CurvaTono.de(_vozGrave(m, azar));
    salida.add(_Muestra(ruta, tonos, _grupo(base), curva.valores, dificil?.valores));
  }
  return salida;
}

/// Un número fijo de 0 a 4 para [s] (hashCode cambia de una vez a otra).
int _grupo(String s) => s.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0xFFFFFF) % 5;

/// Los tonos que se oyen en la grabación [ruta], o null si no sirve.
(String?, String) _tonosDe(String ruta, Map<String, String> pinyin) {
  if (ruta.startsWith('silabas/')) {
    final t = ruta[ruta.length - 1];
    return ('1234'.contains(t) ? t : null, ruta.substring(8, ruta.length - 1));
  }
  final palabra = String.fromCharCodes([for (final h in ruta.substring(9).split('-')) int.parse(h, radix: 16)]);
  final num = pinyin[palabra];
  // Fuera el erhua, y 一 y 不, que cambian de tono según lo que sigue.
  if (num == null || num.contains('_') || palabra.contains('一') || palabra.contains('不')) return (null, palabra);
  final silabas = num.split(' ');
  if (silabas.length != palabra.runes.length || silabas.length > 2) return (null, palabra);
  final tonos = [for (final s in silabas) s[s.length - 1]].join();
  if (tonos.startsWith('5')) return (null, palabra);
  return (tonos == '33' ? '23' : tonos, palabra);
}

/// Más grave (×0.6), más lento y con ruido: el micrófono de un teléfono en un
/// cuarto, no un estudio.
VozGrabada _vozGrave(Int16List m, Random azar) {
  const f = 0.6;
  var tope = 1;
  for (final v in m) {
    if (v.abs() > tope) tope = v.abs();
  }
  const orilla = 3200; // 0.2 s de puro cuarto antes y después
  final n = (m.length / f).floor() - 2;
  final x = Int16List(n + 2 * orilla);
  for (var i = 0; i < x.length; i++) {
    final j = i - orilla;
    var v = (azar.nextDouble() - 0.5) * tope * 0.10;
    if (j >= 0 && j < n) {
      final p = j * f, k = p.floor();
      v += m[k] + (m[k + 1] - m[k]) * (p - k);
    }
    x[i] = v.clamp(-32768, 32767).round();
  }
  return VozGrabada(x, 16000);
}

/// Mide con la quinta parte que cada vez queda fuera.
void _evaluar(List<_Muestra> datos, int silabas) {
  final pruebas = <String, List<double>? Function(_Muestra)>{
    'tal cual': (m) => m.curva,
    'mitad de rango': (m) => [for (final v in m.curva) v * 0.5],
    'voz grave con ruido': (m) => m.dificil,
  };
  final modelos = [for (var g = 0; g < 5; g++) _aprender([for (final m in datos) if (m.grupo != g) m])];
  print('\n$silabas sílaba(s): ${datos.length} grabaciones');
  for (final MapEntry(key: nombre, value: curva) in pruebas.entries) {
    var n = 0, exactas = 0, bien = 0, mal = 0, dudosas = 0, sin = 0;
    // Si te piden otro tono y dices este, ¿se nota?
    var cambiadas = 0, coladas = 0;
    for (final m in datos) {
      final c = curva(m);
      if (c == null) {
        sin++;
        continue;
      }
      final p = _probabilidades(modelos[m.grupo], c);
      if (p.keys.reduce((a, b) => p[a]! >= p[b]! ? a : b) == m.tonos) exactas++;
      // Lo que vería el usuario (los mismos cortes que juez_tono.dart).
      for (var i = 0; i < silabas; i++) {
        n++;
        final por = <String, double>{};
        p.forEach((t, v) => por[t[i]] = (por[t[i]] ?? 0) + v);
        final mejor = por.keys.reduce((a, b) => por[a]! >= por[b]! ? a : b);
        final propio = por[m.tonos[i]] ?? 0;
        for (final otro in const ['1', '2', '3', '4']) {
          if (otro == m.tonos[i]) continue;
          cambiadas++;
          if ((por[otro] ?? 0) >= 0.40 || mejor == otro) coladas++;
        }
        if (propio >= 0.40 || mejor == m.tonos[i]) {
          bien++;
        } else if (por[mejor]! >= 0.80) {
          mal++;
        } else {
          dudosas++;
        }
      }
    }
    String pc(int x, int de) => '${(100 * x / de).toStringAsFixed(1)} %';
    print('  $nombre: exactas ${pc(exactas, datos.length - sin)} · por sílaba: bien ${pc(bien, n)}, '
        'dudosa ${pc(dudosas, n)}, mal marcada ${pc(mal, n)} · otro tono que se cuela '
        '${pc(coladas, cambiadas)} · sin curva $sin');
  }
}

// ── Discriminante lineal ────────────────────────────────────────────────────

Map<String, double> _probabilidades(Map<String, List<double>> modelo, List<double> x) {
  final s = {
    for (final e in modelo.entries)
      e.key: [for (var i = 0; i < x.length; i++) e.value[i] * x[i]].fold(e.value.last, (a, b) => a + b),
  };
  final tope = s.values.reduce(max);
  final e = {for (final p in s.entries) p.key: exp(p.value - tope)};
  final suma = e.values.reduce((a, b) => a + b);
  return {for (final p in e.entries) p.key: p.value / suma};
}

/// Por cada tono, el peso de cada punto y el término fijo.
Map<String, List<double>> _aprender(List<_Muestra> datos) {
  final porTono = <String, List<List<double>>>{};
  for (final m in datos) {
    for (final f in const [1.0, 0.75, 0.5]) {
      porTono.putIfAbsent(m.tonos, () => []).add([for (final v in m.curva) v * f]);
    }
    if (m.dificil != null) porTono[m.tonos]!.add(m.dificil!);
  }
  const n = CurvaTono.puntos;
  final medias = {
    for (final e in porTono.entries)
      e.key: [for (var i = 0; i < n; i++) e.value.fold(0.0, (a, x) => a + x[i]) / e.value.length],
  };
  // Cuánto varían las curvas de un mismo tono; cada tono cuenta igual.
  final c = [for (var i = 0; i < n; i++) List.filled(n, 0.0)];
  for (final e in porTono.entries) {
    final m = medias[e.key]!, p = 1 / (e.value.length * porTono.length);
    for (final x in e.value) {
      for (var i = 0; i < n; i++) {
        final a = (x[i] - m[i]) * p;
        for (var j = 0; j < n; j++) {
          c[i][j] += a * (x[j] - m[j]);
        }
      }
    }
  }
  for (var i = 0; i < n; i++) {
    c[i][i] += 0.3; // para que ningún punto pese de más
  }
  final inversa = _invertir(c);
  return {
    for (final e in medias.entries)
      e.key: () {
        final w = [for (var i = 0; i < n; i++) [for (var j = 0; j < n; j++) inversa[i][j] * e.value[j]].reduce((a, b) => a + b)];
        final fijo = -0.5 * [for (var i = 0; i < n; i++) w[i] * e.value[i]].reduce((a, b) => a + b);
        return [...w, fijo];
      }(),
  };
}

List<List<double>> _invertir(List<List<double>> m) {
  final n = m.length;
  final a = [for (var i = 0; i < n; i++) [...m[i], for (var j = 0; j < n; j++) i == j ? 1.0 : 0.0]];
  for (var c = 0; c < n; c++) {
    var p = c;
    for (var r = c; r < n; r++) {
      if (a[r][c].abs() > a[p][c].abs()) p = r;
    }
    final fila = a[c];
    a[c] = a[p];
    a[p] = fila;
    final d = a[c][c];
    for (var j = 0; j < 2 * n; j++) {
      a[c][j] /= d;
    }
    for (var r = 0; r < n; r++) {
      if (r == c) continue;
      final k = a[r][c];
      for (var j = 0; j < 2 * n; j++) {
        a[r][j] -= k * a[c][j];
      }
    }
  }
  return [for (final f in a) f.sublist(n)];
}
