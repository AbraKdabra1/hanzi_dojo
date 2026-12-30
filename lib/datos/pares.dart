// ─────────────────────────────────────────────────────────────────────────────
// pares.dart — «Sonidos parecidos»
//
// Parejas de sílabas que a quien habla español le suenan casi iguales y en
// chino son palabras distintas: zhī y jī, shān y shāng, bāo y pāo. Se oye una y
// se elige cuál fue; así el oído aprende primero la diferencia, y luego la boca.
//
//   Contraste  → qué se compara (zh y j, -n y -ng…), cómo se dice cada uno y
//                sus parejas de sílabas.
//   ParSonidos → una pregunta: dos sílabas con el mismo tono, cada una con un
//                carácter de ejemplo.
//
// Las grabaciones son las de assets/audio/silabas.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import '../idioma.dart';
import 'audio.dart';

/// Una de las dos sílabas de una pareja.
class SonidoPar {
  const SonidoPar({
    required this.clave,
    required this.archivo,
    required this.caracter,
    required this.pinyin,
    required this.significado,
  });

  /// 'zhi1', 'ju4', 'lv4' (tras j, q, x e y la ü se escribe u, como en pinyin).
  final String clave;

  /// Su grabación en assets/audio/silabas.
  final String archivo;
  final String caracter;
  final String pinyin;
  final String significado;
}

class ParSonidos {
  const ParSonidos(this.a, this.b);

  /// Siempre en el orden del contraste (primero el de zh, luego el de j).
  final SonidoPar a, b;
}

enum Contraste {
  aire('b p', [
    'ba pa', 'bai pai', 'bao pao', 'ban pan', 'bang pang', 'bi pi', 'biao piao', 'bu pu', 'bei pei', 'bing ping', //
    'bian pian', 'da ta', 'dao tao', 'du tu', 'dong tong', 'dian tian', 'ding ting', 'dai tai', 'di ti', 'dan tan',
    'ge ke', 'gai kai', 'gan kan', 'gou kou', 'gu ku', 'guan kuan', 'gang kang',
  ]),
  zhJ('zh j', [
    'zhi ji', 'zha jia', 'zhao jiao', 'zhou jiu', 'zhan jian', 'zhang jiang', 'zhen jin', 'zheng jing', 'zhu ju', //
    'zhuan juan',
  ]),
  chQ('ch q', [
    'chi qi', 'chao qiao', 'chou qiu', 'chan qian', 'chang qiang', 'chen qin', 'cheng qing', 'chu qu', 'chuan quan',
  ]),
  shX('sh x', [
    'shi xi', 'shao xiao', 'shou xiu', 'shan xian', 'shang xiang', 'shen xin', 'sheng xing', 'shu xu', 'sha xia',
  ]),
  nNg('-n -ng', [
    'ban bang', 'fan fang', 'man mang', 'lan lang', 'shan shang', 'wan wang', 'yan yang', 'qian qiang', 'lian liang', //
    'xian xiang', 'jian jiang', 'jin jing', 'xin xing', 'yin ying', 'min ming', 'lin ling', 'qin qing', 'shen sheng',
    'fen feng', 'men meng', 'chen cheng', 'zhen zheng', 'chuan chuang', 'guan guang', 'huan huang',
  ]),
  zC('z c', [
    'zao cao', 'zai cai', 'zi ci', 'zuo cuo', 'zu cu', 'zong cong', 'zan can', 'zang cang',
  ]),
  rL('r l', [
    're le', 'ru lu', 'rong long', 'rou lou', 'rang lang', 'rao lao', 'ran lan', 'reng leng',
  ]),
  uV('u ü', [
    'lu lv', 'nu nv', 'wu yu', 'wan yuan', 'wen yun',
  ]);

  const Contraste(this.sonidos, this.bases);

  /// Los dos sonidos, separados por un espacio.
  final String sonidos;

  /// Parejas de sílabas sin tono ('v' = la ü de lü y nü).
  final List<String> bases;

  /// "zh y j".
  String get nombre {
    final [a, b] = sonidos.split(' ');
    return tr('{0} y {1}', [a, b]);
  }

  /// Cómo se pone la boca.
  String get consejo => switch (this) {
        aire => tr('La diferencia es el aire. Pon la mano frente a la boca: con p, t y k se siente un soplo; con b, d y g, no.'),
        zhJ => tr('zh: la punta de la lengua hacia atrás, sin tocar los dientes. j: la lengua plana, tocando los dientes de abajo, y los labios como en una sonrisa.'),
        chQ => tr('Igual que zh y j, pero con un soplo de aire. ch: la lengua hacia atrás. q: la lengua plana y los labios como en una sonrisa.'),
        shX => tr('sh: la lengua hacia atrás, como al pedir silencio. x: la lengua plana, tocando los dientes de abajo, y los labios como en una sonrisa.'),
        nNg => tr('-n: termina con la punta de la lengua detrás de los dientes. -ng: termina con la lengua atrás, como en «tango» justo antes de la g.'),
        zC => tr('z: como «ts», sin soplo. c: como «ts», con un soplo de aire.'),
        rL => tr('r: la lengua hacia atrás, sin vibrar ni tocar el paladar. l: como en español.'),
        uV => tr('ü: di «i» y, sin mover la lengua, junta los labios como para decir «u».'),
      };

  /// Las preguntas que se pueden hacer: cada pareja en cada tono en que las dos
  /// sílabas tienen grabación y carácter. [caracteres]: (carácter, pinyin con
  /// número, pinyin con acentos, significado), del más común al menos.
  List<ParSonidos> pares(Iterable<(String, String, String, String)> caracteres, Set<String> grabadas) {
    final porClave = <String, SonidoPar>{};
    for (final (caracter, num, acentos, significado) in caracteres) {
      final clave = Audio.claveSilaba(num);
      final archivo = Audio.silabaDisponible(num, grabadas);
      if (clave == null || archivo == null) continue;
      porClave.putIfAbsent(
          clave,
          () => SonidoPar(
              clave: clave, archivo: archivo, caracter: caracter, pinyin: acentos, significado: significado));
    }
    return [
      for (final base in bases)
        for (var tono = 1; tono <= 4; tono++)
          if ((porClave['${base.split(' ').first}$tono'], porClave['${base.split(' ').last}$tono'])
              case (final a?, final b?))
            ParSonidos(a, b),
    ];
  }

  /// [n] preguntas sin repetir pareja mientras alcancen; en cada una, si suena
  /// la primera o la segunda.
  static List<(ParSonidos, bool)> ronda(List<ParSonidos> pares, int n, Random azar) {
    final cola = [...pares]..shuffle(azar);
    return [
      for (var i = 0; i < min(n, cola.length); i++) (cola[i], azar.nextBool()),
    ];
  }
}
