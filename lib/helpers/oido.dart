// ─────────────────────────────────────────────────────────────────────────────
// oido.dart — ¿Se entendió lo que dijiste?
//
// Dos programas oyen tu grabación (plataforma/oido.dart):
//
//   sonidos → sílabas con su tono, tal como sonaron ("sì"): no adivina, así que
//             dice en qué se fue el sonido.
//   escrito → caracteres, como lo escribiría quien te escuchó: se guía también
//             por el resto de la frase.
//
// Revision los pone junto a lo que tocaba decir. Una sílaba cuenta como dicha si
// cualquiera de los dos la entendió: así casi nunca marca algo que estaba bien
// (medido: 1 de cada 100 sílabas en frases y 3 de cada 100 en palabras sueltas).
// Si solo falló el de los sonidos y es una confusión típica (sh/s, zh/z, n/ng…),
// se dice como una observación; igual que el tono, que solo lo da él.
//
// No son errores, sino lo que se oyó: el ruido o el micrófono también cuentan.
// Es lógica pura: no usa el micrófono ni los modelos.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import '../datos/audio.dart';

/// Lo que se oyó en una grabación.
class LoOido {
  const LoOido({required this.sonidos, required this.escrito});

  /// Del modelo de sonidos, que entrega cada sílaba en dos partes ("sh", "ì").
  factory LoOido.dePartes(List<String> partes, String escrito) => LoOido(sonidos: juntar(partes), escrito: escrito);

  /// Sílabas con acentos: ["wǒ", "sì"].
  final List<String> sonidos;

  /// En caracteres: "我是".
  final String escrito;

  bool get vacio => sonidos.isEmpty && escrito.isEmpty;

  static final _inicial = RegExp(r'^(zh|ch|sh|[bpmfdtnlgkhjqxrzcsyw])$');
  static final _final = RegExp(r'^[a-zāáǎàēéěèīíǐìōóǒòūúǔùüǖǘǚǜńňǹḿ]+$');

  /// ["sh", "ì", "d", "e"] → ["shì", "de"]. Lo que no es chino (el modelo
  /// también conoce sonidos del inglés, en mayúsculas) se salta.
  static List<String> juntar(List<String> partes) {
    final silabas = <String>[];
    var inicial = '';
    for (final parte in partes) {
      if (_inicial.hasMatch(parte)) {
        inicial = parte;
      } else {
        if (_final.hasMatch(parte)) silabas.add('$inicial$parte');
        inicial = '';
      }
    }
    return silabas;
  }
}

enum JuicioOido {
  /// Se entendió.
  bien,

  /// Se entendió por lo demás, pero sonó más como otra que se confunde con ella.
  casi,

  /// Se entendió, pero el tono sonó a otro.
  tono,

  /// Sonó a otra sílaba.
  otra,

  /// Esa sílaba no se oyó.
  nada,
}

class SilabaOida {
  const SilabaOida(this.posicion, this.juicio, [this.sono]);

  /// Qué carácter del texto.
  final int posicion;
  final JuicioOido juicio;

  /// Cómo sonó, si no fue como tocaba: "sì".
  final String? sono;

  bool get entendida => juicio != JuicioOido.otra && juicio != JuicioOido.nada;
}

class Revision {
  const Revision(this.silabas);

  final List<SilabaOida> silabas;

  int get entendidas => silabas.where((s) => s.entendida).length;

  /// Se entendió completa (aunque haya algo que cuidar).
  bool get completa => entendidas == silabas.length;

  /// Se entendió tan poco que señalar sílabas no ayuda: ruido, otra frase, o el
  /// micrófono lejos.
  bool get casiNada =>
      entendidas * 3 < silabas.length &&
      (silabas.length > 3 || silabas.every((s) => s.entendida || s.juicio == JuicioOido.nada));

  /// Las que no se entendieron y, después, las que hay que cuidar.
  List<SilabaOida> get porMejorar => [
        ...silabas.where((s) => !s.entendida),
        ...silabas.where((s) => s.juicio == JuicioOido.casi),
        ...silabas.where((s) => s.juicio == JuicioOido.tono),
      ];

  /// Lecturas que valen lo mismo al hablar.
  static const _tambien = {
    'shei': 'shui',
    'shui': 'shei',
    'na': 'nei',
    'nei': 'na',
    'zhe': 'zhei',
    'zhei': 'zhe',
  };

  /// Compara lo oído con [chino], cuyo pinyin es [silabas] (una por carácter;
  /// '' o 'r' donde no hay una sílaba propia). [lecturas] dice cómo suena un
  /// carácter suelto (Audio.leerLecturas): sirve para saber si lo que se
  /// escribió suena igual. null si no hay nada que comparar.
  static Revision? de(String chino, List<String> silabas, LoOido oido, Map<String, String> lecturas) {
    final caracteres = [for (final r in chino.runes) String.fromCharCode(r)];
    if (caracteres.length != silabas.length) return null;
    final toca = <({int donde, String caracter, String sonido, int tono})>[];
    for (final (i, s) in silabas.indexed) {
      final clave = s == 'r' ? null : Audio.claveSilaba(s);
      if (clave == null) continue;
      toca.add((donde: i, caracter: caracteres[i], sonido: _base(clave), tono: _tono(clave)));
    }
    if (toca.isEmpty) return null;

    final sonaron = [
      for (final s in oido.sonidos)
        if (Audio.claveSilaba(s) case final clave?) (silaba: s, sonido: _base(clave), tono: _tono(clave)),
    ];
    final escritos = [
      for (final r in oido.escrito.runes)
        if (Audio.esHan(r)) String.fromCharCode(r),
    ];

    final porSonido = _parejas(toca.length, sonaron.length, (i, j) {
      final a = toca[i], b = sonaron[j];
      if (_suenaIgual(a.sonido, b.sonido)) return a.tono == b.tono ? 0 : 0.2;
      return _seParecen(a.sonido, b.sonido) ? 0.7 : 1;
    });
    final porEscrito = _parejas(toca.length, escritos.length, (i, j) {
      if (toca[i].caracter == escritos[j]) return 0;
      final lectura = lecturas[escritos[j]];
      return lectura != null && _suenaIgual(toca[i].sonido, _base(lectura)) ? 0.1 : 1;
    });

    return Revision([
      for (final (i, t) in toca.indexed)
        () {
          final s = porSonido[i] == null ? null : sonaron[porSonido[i]!];
          if (s != null && _suenaIgual(t.sonido, s.sonido)) {
            final otro = _otroTono(toca[i].caracter, t.tono, s.tono, i + 1 < toca.length ? toca[i + 1].tono : null);
            return SilabaOida(t.donde, otro ? JuicioOido.tono : JuicioOido.bien, otro ? s.silaba : null);
          }
          final e = porEscrito[i] == null ? null : escritos[porEscrito[i]!];
          final lectura = e == null ? null : lecturas[e];
          if (e == t.caracter || (lectura != null && _suenaIgual(t.sonido, _base(lectura)))) {
            return s != null && _seConfunden(t.sonido, s.sonido)
                ? SilabaOida(t.donde, JuicioOido.casi, s.silaba)
                : SilabaOida(t.donde, JuicioOido.bien);
          }
          return s == null ? SilabaOida(t.donde, JuicioOido.nada) : SilabaOida(t.donde, JuicioOido.otra, s.silaba);
        }(),
    ]);
  }

  static String _base(String clave) => clave.substring(0, clave.length - 1);
  static int _tono(String clave) => int.parse(clave[clave.length - 1]);

  static bool _suenaIgual(String a, String b) => a == b || _tambien[a] == b;

  static final _consonante = RegExp(r'^(zh|ch|sh|[bpmfdtnlgkhjqxrzcsyw])');

  /// La misma consonante o el mismo final: así «sì» queda junto a «shì» y no
  /// junto a la sílaba de al lado.
  static bool _seParecen(String a, String b) {
    final ca = _consonante.stringMatch(a) ?? '', cb = _consonante.stringMatch(b) ?? '';
    return ca == cb || a.substring(ca.length) == b.substring(cb.length);
  }

  /// Consonantes que quien habla español suele cambiar.
  static const _confusiones = ['zh z j', 'ch c q zh', 'sh s x', 'r l', 'b p', 'd t', 'g k', 'h k', 'j q', 'z s c'];

  /// ¿Solo cambia una consonante parecida, o la n por la ng?
  static bool _seConfunden(String a, String b) {
    final ca = _consonante.stringMatch(a) ?? '', cb = _consonante.stringMatch(b) ?? '';
    final fa = a.substring(ca.length), fb = b.substring(cb.length);
    if (fa == fb) return _confusiones.any((g) => g.split(' ').contains(ca) && g.split(' ').contains(cb));
    // nǚ y nù: la ü dicha como u.
    if (ca == cb && fa.replaceAll('v', 'u') == fb.replaceAll('v', 'u')) return true;
    return ca == cb && ('${fa}g' == fb || '${fb}g' == fa) && (fa.endsWith('n') || fb.endsWith('n'));
  }

  /// ¿El tono que sonó es otro? No cuentan los que se mueven solos: 一, 不, el
  /// tono neutro, y el tercero, que antes de otra sílaba solo baja (como un
  /// cuarto) y al final o antes de otro tercero sube (como un segundo).
  static bool _otroTono(String caracter, int toca, int sono, int? sigue) {
    if (caracter == '一' || caracter == '不' || toca == 5 || sono == 5 || toca == sono) return false;
    if (toca != 3) return true;
    return !(sigue == null || sigue == 3 ? sono == 2 : sono == 4);
  }

  /// Qué oído va con cada sílaba que tocaba (null: ninguno), con el menor
  /// [costo] en total. Lo que sobra en lo oído no cuenta.
  static List<int?> _parejas(int n, int m, double Function(int i, int j) costo) {
    const falta = 1.0, sobra = 0.6;
    final d = List.generate(n + 1, (i) => List.filled(m + 1, 0.0));
    for (var i = 1; i <= n; i++) {
      d[i][0] = i * falta;
    }
    for (var j = 1; j <= m; j++) {
      d[0][j] = j * sobra;
    }
    for (var i = 1; i <= n; i++) {
      for (var j = 1; j <= m; j++) {
        d[i][j] = min(d[i - 1][j - 1] + costo(i - 1, j - 1), min(d[i - 1][j] + falta, d[i][j - 1] + sobra));
      }
    }
    final parejas = List<int?>.filled(n, null);
    var i = n, j = m;
    while (i > 0 && j > 0) {
      if ((d[i][j] - d[i - 1][j - 1] - costo(i - 1, j - 1)).abs() < 1e-9) {
        parejas[--i] = --j;
      } else if ((d[i][j] - d[i - 1][j] - falta).abs() < 1e-9) {
        i--;
      } else {
        j--;
      }
    }
    return parejas;
  }
}
