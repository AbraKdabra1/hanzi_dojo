// ─────────────────────────────────────────────────────────────────────────────
// juez_tono.dart — ¿A qué tono se parece esta curva?
//
// Compara la curva de tu voz (tono_voz.dart) con las de miles de sílabas y
// palabras dichas por nativos: datos/modelo_tonos.dart trae, ya resumido, cómo
// es la curva de cada tono y de cada pareja de tonos (lo calcula
// herramientas_datos/tonos/entrenar.dart; es un discriminante lineal).
//
// Solo juzga una o dos sílabas: en algo más largo la entonación de la frase
// mueve los tonos y el resultado engañaría.
//
// Es una ayuda, no un examen: si la curva no se parece claramente a otro tono,
// dice «dudoso» en vez de marcar un error.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import '../datos/modelo_tonos.dart';
import 'tono_voz.dart';

enum JuicioTono {
  /// Se parece al tono que tocaba.
  bien,

  /// Se parece claramente a otro.
  otro,

  /// Ni una cosa ni la otra.
  dudoso,
}

class SilabaJuzgada {
  const SilabaJuzgada({required this.esperado, required this.parecido, required this.juicio});

  final int esperado;

  /// El tono al que más se parece.
  final int parecido;
  final JuicioTono juicio;
}

class JuezTono {
  JuezTono._();

  /// A partir de esto, tu tono cuenta como el que tocaba.
  static const _alcanza = 0.40;

  /// Y a partir de esto, como otro.
  static const _seguro = 0.80;

  /// ¿Se puede juzgar una palabra con estos tonos?
  static bool puede(List<int> tonos) => _modelo(tonos.length)?.containsKey(comoSuenan(tonos).join()) ?? false;

  /// Cómo se dicen de verdad: 3.º + 3.º suena 2.º + 3.º.
  static List<int> comoSuenan(List<int> tonos) =>
      tonos.length == 2 && tonos[0] == 3 && tonos[1] == 3 ? const [2, 3] : tonos;

  static Map<String, List<double>>? _modelo(int silabas) => switch (silabas) {
        1 => kModeloUnaSilaba,
        2 => kModeloDosSilabas,
        _ => null,
      };

  /// Qué tan probable es cada tono (o pareja) para [curva]; suman 1.
  static Map<String, double> probabilidades(CurvaTono curva, int silabas) {
    final modelo = _modelo(silabas)!;
    final puntos = {
      for (final MapEntry(:key, value: w) in modelo.entries)
        key: () {
          var s = w.last;
          for (var i = 0; i < curva.valores.length; i++) {
            s += w[i] * curva.valores[i];
          }
          return s;
        }(),
    };
    final tope = puntos.values.reduce(max);
    final e = {for (final p in puntos.entries) p.key: exp(p.value - tope)};
    final suma = e.values.reduce((a, b) => a + b);
    return {for (final p in e.entries) p.key: p.value / suma};
  }

  /// Sílaba por sílaba, ¿salió el tono que tocaba?
  static List<SilabaJuzgada> juzgar(CurvaTono curva, List<int> tonos) {
    final esperados = comoSuenan(tonos);
    final p = probabilidades(curva, esperados.length);
    return [
      for (var i = 0; i < esperados.length; i++)
        () {
          // Lo que suma cada tono en esta sílaba, sea cual sea la otra.
          final porTono = <int, double>{};
          for (final e in p.entries) {
            final t = int.parse(e.key[i]);
            porTono[t] = (porTono[t] ?? 0) + e.value;
          }
          final mejor = porTono.keys.reduce((a, b) => porTono[a]! >= porTono[b]! ? a : b);
          final propio = porTono[esperados[i]] ?? 0;
          return SilabaJuzgada(
            esperado: esperados[i],
            parecido: mejor,
            juicio: propio >= _alcanza || mejor == esperados[i]
                ? JuicioTono.bien
                : porTono[mejor]! >= _seguro
                    ? JuicioTono.otro
                    : JuicioTono.dudoso,
          );
        }(),
    ];
  }
}
