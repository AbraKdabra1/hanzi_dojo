// ─────────────────────────────────────────────────────────────────────────────
// tono_voz.dart — La curva del tono de una voz
//
// En chino el tono es cómo sube o baja la voz dentro de la sílaba. Aquí se saca
// esa curva de una grabación corta (una palabra) para dibujarla sobre la de un
// hablante nativo y decir a qué tono se parece.
//
//   VozGrabada    → el sonido tal como sale del micrófono (solo en memoria).
//   seguirTono()  → cuántas veces por segundo vibra la voz, cada 10 ms (YIN:
//                   de Cheveigné y Kawahara, 2002), en semitonos; null donde no
//                   hay voz (silencios, y consonantes como «s» o «t»).
//   seOyeAlgo()   → si en la grabación quedó algo más que silencio.
//   CurvaTono     → esa línea recortada a lo que dijiste, estirada a [puntos]
//                   puntos y centrada en 0: así una voz grave y una aguda, o una
//                   lenta y una rápida, se pueden comparar.
//
// Es matemática pura, sin red y sin archivos: funciona igual en el teléfono, en
// el navegador y en las pruebas. A qué tono se parece lo decide
// juez_tono.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';
import 'dart:typed_data';

/// Un sonido grabado: una sola pista, de −32768 a 32767.
class VozGrabada {
  const VozGrabada(this.muestras, this.tasa);

  final Int16List muestras;

  /// Muestras por segundo.
  final int tasa;

  Duration get duracion => Duration(milliseconds: muestras.length * 1000 ~/ tasa);
}

/// Qué pudo pasar con una grabación de la que no salió una curva.
enum ProblemaVoz {
  /// No se oyó nada, o muy bajito.
  silencio,

  /// Hubo sonido, pero no una voz que se pueda seguir (ruido, un susurro).
  sinTono,
}

class CurvaTono {
  const CurvaTono(this.valores);

  /// Cuántos puntos tiene toda curva.
  static const puntos = 20;

  /// Semitonos por encima (+) o por debajo (−) del promedio de la propia
  /// curva, repartidos parejo de principio a fin.
  final List<double> valores;

  /// Cuánto sube y baja, en semitonos.
  double get rango => valores.reduce(max) - valores.reduce(min);

  /// La curva de una grabación, o qué falló.
  static (CurvaTono?, ProblemaVoz?) de(VozGrabada voz) {
    final (tono, problema) = seguirTono(voz);
    if (problema != null) return (null, problema);
    final curva = CurvaTono.deTono(tono);
    return (curva, curva == null ? ProblemaVoz.sinTono : null);
  }

  /// Recorta, rellena los huecos (las consonantes sordas) y estira.
  static CurvaTono? deTono(List<double?> tono) {
    var a = tono.indexWhere((t) => t != null);
    var b = tono.lastIndexWhere((t) => t != null);
    if (a < 0 || b - a < 6) return null; // menos de 70 ms de voz
    // El primer y el último instante suelen salir torcidos (el arranque de la
    // voz y el aire del final).
    if (b - a > 14) {
      a++;
      b--;
      while (tono[a] == null) {
        a++;
      }
      while (tono[b] == null) {
        b--;
      }
    }
    final lleno = List<double>.filled(b - a + 1, 0);
    var antes = a;
    for (var i = a; i <= b; i++) {
      if (tono[i] == null) continue;
      for (var k = antes; k <= i; k++) {
        final p = i == antes ? 1.0 : (k - antes) / (i - antes);
        lleno[k - a] = tono[antes]! * (1 - p) + tono[i]! * p;
      }
      antes = i;
    }
    final v = estirar(lleno, puntos);
    final media = v.reduce((x, y) => x + y) / v.length;
    return CurvaTono([for (final x in v) x - media]);
  }

  /// [lista] con [n] puntos, repartidos parejo.
  static List<double> estirar(List<double> lista, int n) => [
        for (var i = 0; i < n; i++)
          () {
            final x = lista.length == 1 ? 0.0 : i * (lista.length - 1) / (n - 1);
            final k = min(x.floor(), lista.length - 1), k2 = min(k + 1, lista.length - 1);
            return lista[k] + (lista[k2] - lista[k]) * (x - k);
          }(),
      ];

  /// Para guardar las curvas nativas en la base: un byte por punto (décimas de
  /// semitono, de −12.7 a 12.7).
  Uint8List aBytes() => Uint8List.fromList([for (final v in valores) ((v * 10).round().clamp(-127, 127)) + 128]);

  factory CurvaTono.desdeBytes(List<int> bytes) => CurvaTono([for (final b in bytes) (b - 128) / 10]);
}

// Precios del camino: qué tan caro es decir que no hay voz donde suena algo,
// empezar o dejar de tener voz, saltar una octava en 10 ms y elegir un período
// más largo. Elegidos midiendo las 1,707 sílabas nativas.
const _costoSinVoz = 0.6, _costoCambio = 0.3, _costoSalto = 1.2, _costoLargo = 0.03;

/// Un valle de YIN peor que esto no es una voz.
const _peorValle = 0.8;

/// Cada cuánto se mide el tono.
const pasoTonoMs = 10;

/// El tono cada 10 ms, en semitonos (0 = 100 Hz); null donde no hay voz.
(List<double?>, ProblemaVoz?) seguirTono(VozGrabada voz) {
  final (x, tasa) = _reducir(voz);
  final paso = tasa * pasoTonoMs ~/ 1000;
  final lagMin = tasa ~/ 520, lagMax = tasa ~/ 62; // de 62 a 520 Hz
  final ventana = tasa * 20 ~/ 1000;
  final n = (x.length - ventana - lagMax - 1) ~/ paso;
  if (n < 8) return (const [], ProblemaVoz.silencio);

  // Cuánto suena cada instante.
  final fuerza = Float64List(n);
  for (var i = 0; i < n; i++) {
    var s = 0.0;
    final o = i * paso;
    for (var j = 0; j < ventana; j++) {
      s += x[o + j] * x[o + j];
    }
    fuerza[i] = sqrt(s / ventana);
  }
  final orden = fuerza.toList()..sort();
  final tope = orden[(n * 0.98).floor()];
  final fondo = orden[(n * 0.10).floor()];
  if (tope < _fuerzaMinima) return (const [], ProblemaVoz.silencio);
  // Por debajo de esto es el cuarto, no la voz.
  final umbral = max(tope * 0.10, min(fondo * 2.5, tope * 0.35));

  // Por cada instante, los períodos posibles (los valles de YIN) y qué tan
  // malo es cada uno. Con uno solo, el más parecido, la voz «saltaría» de
  // octava; se guardan varios y al final se elige el camino más suave.
  final d = Float64List(lagMax + 2);
  final posibles = List<List<(double, double)>>.generate(n, (_) => const []);
  for (var i = 0; i < n; i++) {
    if (fuerza[i] < umbral) continue;
    final o = i * paso;
    // YIN: cuánto se parece el sonido a sí mismo [lag] muestras después.
    var suma = 0.0;
    d[0] = 1;
    for (var lag = 1; lag <= lagMax + 1; lag++) {
      var s = 0.0;
      for (var j = 0; j < ventana; j++) {
        final e = x[o + j] - x[o + j + lag];
        s += e * e;
      }
      suma += s;
      d[lag] = suma == 0 ? 1 : s * lag / suma;
    }
    final valles = <(double, double)>[];
    for (var lag = lagMin; lag <= lagMax; lag++) {
      final y0 = d[lag - 1], y1 = d[lag], y2 = d[lag + 1];
      if (y1 > _peorValle || y1 > y0 || y1 >= y2) continue;
      // El valle de verdad queda entre dos muestras: se afina con una parábola.
      final curva = y0 - 2 * y1 + y2;
      final ajuste = curva.abs() < 1e-9 ? 0.0 : (0.5 * (y0 - y2) / curva).clamp(-0.5, 0.5);
      final fondoValle = max(0.0, y1 - 0.25 * (y0 - y2) * ajuste);
      // El doble de un período siempre se parece igual: de dos valles casi
      // iguales, el corto.
      valles.add((log((lag + ajuste) / tasa) / ln2, fondoValle + _costoLargo * log(lag / lagMin) / ln2));
    }
    valles.sort((p, q) => p.$2.compareTo(q.$2));
    posibles[i] = valles.take(6).toList();
  }

  // El camino más barato (Viterbi). El estado 0 es «aquí no hay voz».
  var costo = <double>[0];
  final desde = List<List<int>>.generate(n, (_) => const []);
  for (var i = 0; i < n; i++) {
    final antes = i == 0 ? const <(double, double)>[] : posibles[i - 1];
    final ahora = posibles[i];
    final nuevo = List<double>.filled(ahora.length + 1, double.infinity);
    final de = List<int>.filled(ahora.length + 1, 0);
    for (var j = 0; j <= ahora.length; j++) {
      final propio = j == 0 ? (fuerza[i] < umbral ? 0.0 : _costoSinVoz) : ahora[j - 1].$2;
      for (var k = 0; k <= antes.length; k++) {
        final paso = j == 0 && k == 0
            ? 0.0
            : j == 0 || k == 0
                ? _costoCambio
                : _costoSalto * (ahora[j - 1].$1 - antes[k - 1].$1).abs();
        final total = costo[k] + paso + propio;
        if (total < nuevo[j]) {
          nuevo[j] = total;
          de[j] = k;
        }
      }
    }
    costo = nuevo;
    desde[i] = de;
  }
  final hz = List<double?>.filled(n, null);
  var j = 0;
  for (var k = 1; k < costo.length; k++) {
    if (costo[k] < costo[j]) j = k;
  }
  for (var i = n - 1; i >= 0; i--) {
    if (j > 0) hz[i] = pow(2, -posibles[i][j - 1].$1).toDouble();
    j = desde[i][j];
  }

  // El tono vive en la vocal: la «l», la «m» o la «r» del principio, más
  // bajitas, solo dicen cómo se llega a él.
  for (var i = 0; i < n && fuerza[i] < tope * 0.4; i++) {
    hz[i] = null;
  }

  final tono = [for (final f in hz) f == null ? null : 12 * log(f / 100) / ln2];
  _limpiar(tono);
  if (tono.where((t) => t != null).length < 7) return (tono, ProblemaVoz.sinTono);
  return (tono, null);
}

/// A unas 8,000 muestras por segundo (sobra para la voz, y es cuatro veces más
/// rápido que con 16,000), entre −1 y 1.
(Float64List, int) _reducir(VozGrabada voz) {
  final f = max(1, (voz.tasa / 8000).round());
  final m = voz.muestras;
  final x = Float64List(m.length ~/ f);
  // Media de los vecinos: quita lo agudo que se confundiría al bajar la tasa.
  for (var i = 0; i < x.length; i++) {
    var s = 0.0;
    var c = 0;
    for (var j = i * f - f ~/ 2; j <= i * f + f ~/ 2; j++) {
      if (j < 0 || j >= m.length) continue;
      s += m[j];
      c++;
    }
    x[i] = s / c / 32768;
  }
  // Sin el zumbido grave de la mano o de la mesa (paso alto suave).
  var media = 0.0;
  for (var i = 0; i < x.length; i++) {
    media += (x[i] - media) * 0.02;
    x[i] -= media;
  }
  return (x, voz.tasa ~/ f);
}

/// Quita saltos de octava, tramos sueltos y puntos disparados.
void _limpiar(List<double?> t) {
  final con = [for (final v in t) ?v]..sort();
  if (con.isEmpty) return;
  final centro = con[con.length ~/ 2];
  for (var i = 0; i < t.length; i++) {
    final v = t[i];
    if (v == null) continue;
    // Una voz no se va a más de una octava y media de su centro en una palabra.
    if (v - centro > 18 || centro - v > 18) t[i] = null;
  }
  // Tramos seguidos de voz: se cortan donde salta más de 6 semitonos en 10 ms.
  final tramos = <(int, int)>[];
  var a = -1;
  for (var i = 0; i <= t.length; i++) {
    final corta = i == t.length || t[i] == null || (a >= 0 && i > a && t[i - 1] != null && (t[i]! - t[i - 1]!).abs() > 6);
    if (a >= 0 && corta) {
      tramos.add((a, i - 1));
      a = -1;
    }
    if (i < t.length && t[i] != null && a < 0) a = i;
  }
  if (tramos.isEmpty) return;
  double medio((int, int) r) {
    final v = [for (var i = r.$1; i <= r.$2; i++) t[i]!]..sort();
    return v[v.length ~/ 2];
  }

  final mayor = tramos.reduce((p, q) => q.$2 - q.$1 > p.$2 - p.$1 ? q : p);
  final eje = medio(mayor);
  for (final r in tramos) {
    if (r == mayor) continue;
    // Un tramo una octava arriba o abajo del principal es el mismo tono mal
    // contado: se regresa a su lugar.
    final dif = medio(r) - eje;
    if (dif.abs() > 9.5) {
      final mover = dif > 0 ? -12.0 : 12.0;
      for (var i = r.$1; i <= r.$2; i++) {
        t[i] = t[i]! + mover;
      }
    }
    // Menos de 40 ms: un chasquido, no una vocal.
    if (r.$2 - r.$1 < 3) {
      for (var i = r.$1; i <= r.$2; i++) {
        t[i] = null;
      }
    }
  }
  // Mediana de cinco.
  final copia = List.of(t);
  for (var i = 0; i < t.length; i++) {
    if (copia[i] == null) continue;
    final v = [
      for (var k = max(0, i - 2); k <= min(t.length - 1, i + 2); k++) ?copia[k],
    ]..sort();
    t[i] = v[v.length ~/ 2];
  }
}

/// Por debajo de esto (de 0 a 1) no hay voz, solo el cuarto.
const _fuerzaMinima = 0.004;

/// ¿Se oye algo en [voz], o quedó en silencio? No distingue voz de ruido.
bool seOyeAlgo(VozGrabada voz) {
  final (x, tasa) = _reducir(voz);
  final ventana = max(1, tasa * 20 ~/ 1000);
  final fuerza = <double>[];
  for (var o = 0; o + ventana <= x.length; o += ventana) {
    var s = 0.0;
    for (var j = 0; j < ventana; j++) {
      s += x[o + j] * x[o + j];
    }
    fuerza.add(sqrt(s / ventana));
  }
  if (fuerza.isEmpty) return false;
  fuerza.sort();
  return fuerza[(fuerza.length * 0.98).floor()] >= _fuerzaMinima;
}

/// La misma grabación lista para oírse: sin el silencio de las orillas y con
/// buen volumen (los teléfonos graban bajito).
VozGrabada paraOir(VozGrabada voz) {
  final m = voz.muestras;
  var tope = 0;
  for (final v in m) {
    tope = max(tope, v.abs());
  }
  if (tope < 100) return voz;
  final umbral = tope * 0.06, margen = voz.tasa * 15 ~/ 100;
  final a = max(0, m.indexWhere((v) => v.abs() > umbral) - margen);
  final b = min(m.length, m.lastIndexWhere((v) => v.abs() > umbral) + margen);
  final sube = min(8.0, 29000 / tope);
  return VozGrabada(
    Int16List.fromList([for (var i = a; i < b; i++) (m[i] * sube).round().clamp(-32768, 32767)]),
    voz.tasa,
  );
}
