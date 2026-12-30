// ─────────────────────────────────────────────────────────────────────────────
// frases.dart — Frases esenciales (Practicar → Frases esenciales)
//
//   Situacion     → saludos, cortesía, compras… en el orden en que se muestran
//                   (el mismo que SITUACIONES en construir_db.py).
//   Oracion       → una oración en chino con su lectura y su traducción: lo
//                   que tienen en común estas frases y las del camino.
//   Frase         → una frase de la tabla c.frases, con tu avance.
//   AvanceFrases  → cuántas frases de una situación llevas.
//   Ejercicios    → qué frases entran en una ronda (elegirRonda), las
//                   opciones de «Escuchar y elegir» (PreguntaFrase) y las
//                   fichas de «Armar la frase» (ArmarFrase).
//
// Las frases vienen de herramientas_datos/fuentes/frases/frases_esenciales.tsv.
// Las consultas están en repositorio_frases.dart; las pantallas, en
// screens/pantalla_frases.dart y screens/pantalla_ejercicio_frases.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';
import 'dart:math';

import 'modelos.dart';
import 'srs.dart';
import '../idioma.dart';

/// En qué situación se usa una frase.
enum Situacion {
  saludos('saludos'),
  cortesia('cortesia'),
  presentarse('presentarse'),
  comunicarse('comunicarse'),
  compras('compras'),
  comida('comida'),
  transporte('transporte'),
  emergencias('emergencias');

  const Situacion(this.clave);

  /// Como viene en la base ('saludos').
  final String clave;

  /// Nombre en el idioma de la interfaz.
  String get nombre => switch (this) {
        saludos => tr('Saludos'),
        cortesia => tr('Cortesía'),
        presentarse => tr('Presentarse'),
        comunicarse => tr('Para comunicarte'),
        compras => tr('Compras'),
        comida => tr('Comida'),
        transporte => tr('Direcciones y transporte'),
        emergencias => tr('Emergencias'),
      };

  /// null si la base trae una situación que esta versión de la app no conoce.
  static Situacion? deClave(String clave) {
    for (final s in values) {
      if (s.clave == clave) return s;
    }
    return null;
  }
}

/// Una palabra de una frase: una ficha del ejercicio de ordenar.
typedef PalabraFrase = ({String chino, String pinyin});

/// Una oración en chino, por palabras, con su lectura y su traducción.
class Oracion {
  const Oracion({
    required this.id,
    required this.chino,
    required this.pinyin,
    required this.silabas,
    required this.palabras,
    required this.espanol,
    required this.ingles,
  });

  final int id;

  /// "这个多少钱？"
  final String chino;

  /// Por palabras, como se muestra: "zhège duōshao qián?".
  final String pinyin;

  /// Una sílaba con acentos por carácter de [chino] ('' en la puntuación; 'r'
  /// en el 儿 del erhua), para que BotonVoz lea cada carácter con su lectura
  /// en esta frase.
  final List<String> silabas;

  /// Las palabras de la frase, en orden.
  final List<PalabraFrase> palabras;

  final String espanol;
  final String ingles;

  /// Traducción en el idioma de la interfaz.
  String get traduccion => Idioma.ingles ? ingles : espanol;

  /// De qué va (se ve encima al conocerla) y con cuáles se confunde mejor en
  /// los ejercicios.
  String? get tema => null;

  /// Cuándo se usa o qué se puede cambiar; null si no hay.
  String? get nota => null;

  static List<String> leerSilabas(Object? json) => (jsonDecode(json as String) as List).cast<String>();

  static List<PalabraFrase> leerPalabras(Object? json) => [
        for (final p in (jsonDecode(json as String) as List).cast<Map<String, Object?>>())
          (chino: p['chino'] as String, pinyin: p['pinyin'] as String),
      ];

  @override
  bool operator ==(Object other) => other is Oracion && other.runtimeType == runtimeType && other.id == id;

  @override
  int get hashCode => Object.hash(runtimeType, id);
}

/// Una frase esencial. Su [id] es un número fijo (no de fila: el archivo de
/// frases nunca lo cambia ni lo reutiliza) y tu avance se guarda con él.
class Frase extends Oracion {
  const Frase({
    required super.id,
    required this.situacion,
    required this.orden,
    required super.chino,
    required super.pinyin,
    required super.silabas,
    required super.palabras,
    required super.espanol,
    required super.ingles,
    required this.nota,
    required this.nivelHsk,
    this.progreso,
  });

  final Situacion situacion;

  /// Posición dentro de su situación: 1, 2, 3…
  final int orden;

  @override
  String get tema => situacion.nombre;

  /// Solo está en español.
  @override
  final String? nota;

  /// El nivel HSK más alto de sus caracteres.
  final int nivelHsk;

  /// Tu avance con esta frase (null si nunca la has practicado).
  final Progreso? progreso;

  factory Frase.desdeFila(Map<String, Object?> f, Situacion situacion) => Frase(
        id: f['id'] as int,
        situacion: situacion,
        orden: f['orden'] as int,
        chino: f['chino'] as String,
        pinyin: f['pinyin'] as String,
        silabas: Oracion.leerSilabas(f['silabas']),
        palabras: Oracion.leerPalabras(f['palabras']),
        espanol: f['espanol'] as String,
        ingles: f['ingles'] as String,
        nota: f['nota'] as String?,
        nivelHsk: f['nivel_hsk'] as int,
        progreso: Progreso.desdeFila(f),
      );
}

/// Avance de las frases de una situación.
class AvanceFrases {
  const AvanceFrases({
    required this.situacion,
    required this.total,
    required this.estudiadas,
    required this.dominadas,
  });

  final Situacion situacion;
  final int total;
  final int estudiadas;
  final int dominadas;
}

// ═══════════════════════════════════════════════════════════════════════════
// Ejercicios
// ═══════════════════════════════════════════════════════════════════════════

/// Las frases de una ronda: primero las que tocan hoy (la que lleva más
/// tiempo esperando primero), después las que nunca has practicado, en orden,
/// y si aún faltan, otras que ya practicaste, al azar.
List<Frase> elegirRonda(List<Frase> frases, Random azar, {required DateTime ahora, int cantidad = 10}) {
  bool toca(Frase f) => f.progreso != null && !f.progreso!.proximoRepaso.isAfter(ahora);
  final vencidas = [for (final f in frases) if (toca(f)) f]
    ..sort((a, b) => a.progreso!.proximoRepaso.compareTo(b.progreso!.proximoRepaso));
  final nuevas = [for (final f in frases) if (f.progreso == null) f];
  final otras = [for (final f in frases) if (f.progreso != null && !toca(f)) f]..shuffle(azar);
  return [...vencidas, ...nuevas, ...otras].take(cantidad).toList();
}

/// Cómo se califica una respuesta: bien a la primera, Medio (con opciones o
/// fichas a la vista, acertar no demuestra que sea fácil); si no, Difícil
/// (vuelve mañana).
Calificacion calificacionFrase({required bool bien}) => bien ? Calificacion.medio : Calificacion.dificil;

/// «Escuchar y elegir»: suena la frase y se elige qué significa.
class PreguntaFrase {
  const PreguntaFrase(this.objetivo, this.opciones);

  final Oracion objetivo;
  final List<Oracion> opciones;

  int get correcta => opciones.indexOf(objetivo);

  /// [objetivo] más 3 distractores de [otras]: primero de su mismo tema (así
  /// no basta con reconocerlo) y nunca con la misma traducción ni el mismo
  /// texto.
  static PreguntaFrase armar(Oracion objetivo, List<Oracion> otras, Random azar, {int cantidad = 4}) {
    final candidatas = [for (final f in otras) if (f.chino != objetivo.chino) f];
    final misma = [for (final f in candidatas) if (f.tema == objetivo.tema) f]..shuffle(azar);
    final resto = [for (final f in candidatas) if (f.tema != objetivo.tema) f]..shuffle(azar);
    final elegidas = <Oracion>[];
    final traducciones = {objetivo.traduccion};
    for (final f in [...misma, ...resto]) {
      if (elegidas.length >= cantidad - 1) break;
      if (traducciones.add(f.traduccion)) elegidas.add(f);
    }
    return PreguntaFrase(objetivo, [objetivo, ...elegidas]..shuffle(azar));
  }
}

/// «Armar la frase»: se ve la traducción y se tocan las fichas en orden.
class ArmarFrase {
  const ArmarFrase(this.objetivo, this.fichas);

  final Oracion objetivo;

  /// Las piezas de la frase y algunas que sobran, revueltas.
  final List<PalabraFrase> fichas;

  /// ¿Las fichas elegidas, en ese orden, dicen la frase? Se compara el texto:
  /// dos fichas iguales (谢 y 谢) dan lo mismo. También vale con el momento
  /// del otro lado del sujeto (今天我去, 我今天去).
  bool esCorrecta(List<PalabraFrase> elegidas) {
    final dicho = elegidas.map((p) => p.chino).join();
    final piezas = [for (final p in objetivo.palabras) p.chino];
    return dicho == piezas.join() || dicho == otroOrden(piezas)?.join();
  }

  static final _noChino = RegExp(r'[^\p{Script=Han}]', unicode: true);

  /// Los caracteres chinos de [texto], sin espacios ni signos.
  static String soloChino(String texto) => texto.replaceAll(_noChino, '');

  /// ¿Lo que se tecleó dice [o]? Los signos no cuentan, y 他, 她 y 它 suenan
  /// igual: vale cualquiera.
  static bool bienTecleada(Oracion o, String texto) {
    String igualar(String t) => t.replaceAll(RegExp('[她它]'), '他');
    final dicho = igualar(soloChino(texto));
    final piezas = [for (final p in o.palabras) igualar(p.chino)];
    return dicho == piezas.join() || dicho == otroOrden(piezas)?.join();
  }

  static const _momentos = {
    '今天', '明天', '昨天', '现在', '今年', '明年', '去年', '早上', '上午', '中午', '下午', '晚上', '白天', '星期天', //
  };
  static const _personas = {'我', '你', '您', '他', '她', '它', '我们', '你们', '他们', '她们', '大家'};
  static const _numeros = {'一', '二', '两', '三', '四', '五', '六', '七', '八', '九', '十', '十一', '十二', '几', '半'};

  /// [piezas] con el momento y el sujeto intercambiados, si empieza por ellos:
  /// 明天 + 我们 + 去… ↔ 我们 + 明天 + 去… null si no es de esas.
  static List<String>? otroOrden(List<String> piezas) {
    /// Dónde termina el momento que empieza en [i] (早上 + 七 + 点, 星期 + 六).
    int finMomento(int i) {
      final inicio = i;
      while (i < piezas.length) {
        if (_momentos.contains(piezas[i])) {
          i++;
        } else if (piezas[i] == '星期' && i + 1 < piezas.length && _numeros.contains(piezas[i + 1])) {
          i += 2;
        } else if (i > inicio && i + 1 < piezas.length && _numeros.contains(piezas[i]) && piezas[i + 1] == '点') {
          i += 2;
          if (i < piezas.length && piezas[i] == '半') i++;
        } else {
          break;
        }
      }
      return i;
    }

    if (piezas.isEmpty) return null;
    final fin = finMomento(0);
    if (fin > 0) {
      if (fin + 1 >= piezas.length || !_personas.contains(piezas[fin])) return null;
      return [piezas[fin], ...piezas.take(fin), ...piezas.skip(fin + 1)];
    }
    if (!_personas.contains(piezas.first)) return null;
    final despues = finMomento(1);
    if (despues == 1 || despues >= piezas.length) return null;
    return [...piezas.sublist(1, despues), piezas.first, ...piezas.skip(despues)];
  }

  /// Las piezas de [objetivo] son sus palabras; si es una sola (谢谢, 服务员),
  /// sus caracteres. Se agregan [sobrantes] palabras de [otras] que no estén
  /// en la frase, y se revuelven sin dejarlas ya en orden.
  static ArmarFrase armar(Oracion objetivo, List<Oracion> otras, Random azar, {int sobrantes = 2}) {
    final piezas = objetivo.palabras.length > 1
        ? objetivo.palabras
        : [
            for (var i = 0; i < objetivo.chino.length; i++)
              if (objetivo.silabas[i].isNotEmpty) (chino: objetivo.chino[i], pinyin: objetivo.silabas[i]),
          ];
    final usadas = {for (final p in piezas) p.chino};
    final candidatas = [
      for (final f in otras)
        if (f != objetivo) ...f.palabras,
    ]..shuffle(azar);
    final extra = <PalabraFrase>[];
    for (final p in candidatas) {
      if (extra.length >= sobrantes) break;
      if (usadas.add(p.chino)) extra.add(p);
    }
    final fichas = [...piezas, ...extra];
    bool enOrden() =>
        fichas.take(piezas.length).map((p) => p.chino).join() == piezas.map((p) => p.chino).join();
    for (var intento = 0; intento < 20 && (intento == 0 || enOrden()); intento++) {
      fichas.shuffle(azar);
    }
    return ArmarFrase(objetivo, fichas);
  }
}
