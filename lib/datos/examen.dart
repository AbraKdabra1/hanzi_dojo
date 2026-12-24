// ─────────────────────────────────────────────────────────────────────────────
// examen.dart — Simulacros HSK y examen de ubicación
//
// Simulacro: con tiempo y sin decirte si acertaste hasta el final. Se aprueba
// con 60 de 100. Hay dos formatos:
//   · Los niveles que ya tienen su camino usan los tamaños y tiempos del examen
//     nuevo ([formatosNuevos]) y preguntan sus palabras y sus oraciones. HSK 1:
//     20 de escucha y 20 de lectura; HSK 2 y 3 suman 10 de escritura, y HSK 4,
//     con más textos, 6. En HSK 5 y 6 toda la escritura del examen son
//     redacciones: aquí cuentan la escucha y la lectura, con sus minutos (35
//     y 35 preguntas en 25 y 35 minutos; 40 y 40 en 30 y 40). Los tipos de
//     pregunta son nuestros:
//       escucha   → una palabra y su significado; una oración y si la
//                   traducción es cierta; una oración y su traducción; un texto
//                   corto y qué dice.
//       lectura   → una palabra y su significado; cómo se escribe; una oración
//                   y su traducción; el hueco de una oración; un texto corto.
//       escritura → poner en orden una oración; escribir a mano el carácter
//                   que falta, a partir de su pinyin.
//     El examen de hablar es aparte: aquí es una parte que no cuenta
//     (pantalla_parte_oral.dart). Desde HSK 4 tampoco cuenta el párrafo
//     (pantalla_parrafo.dart): la app no sabe calificarlo.
//   · Los demás siguen con el de antes, 30 preguntas de palabras: escucha,
//     lectura y caracteres (10 de cada una).
//
// Ubicación: sube de nivel en nivel con 5 preguntas por nivel (3 de lectura
// y 2 de escucha). Si aciertas 4 o más pasas al siguiente; si no, ahí está tu
// nivel para empezar.
//
// Se guarda en la tabla ejercicios (tipo 'examen'): elemento 'simulacro:3' o
// 'ubicacion', respuesta = la calificación (0-100) o el nivel sugerido.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import '../idioma.dart';
import 'camino.dart';
import 'frases.dart';
import 'modelos.dart';
import 'practica.dart';

enum SeccionExamen {
  escucha,
  lectura,
  caracteres,
  escritura;

  String get nombre => switch (this) {
        SeccionExamen.escucha => tr('Escucha'),
        SeccionExamen.lectura => tr('Lectura'),
        SeccionExamen.caracteres => tr('Caracteres'),
        SeccionExamen.escritura => tr('Escritura'),
      };
}

/// Qué se pregunta.
enum ClasePregunta {
  /// Una palabra → su significado.
  palabra,

  /// Un significado y su pinyin → cómo se escribe.
  escritura,

  /// Una oración → su traducción.
  frase,

  /// Una oración y una traducción → ¿es cierta?
  verdad,

  /// Una oración con un hueco → la palabra que falta.
  hueco,

  /// Un texto corto → la respuesta a una pregunta.
  texto,

  /// Las palabras de una oración → ponerlas en orden.
  ordenar,

  /// Una oración con un hueco y su pinyin → el carácter, a mano.
  trazar;

  /// Las opciones van en chino.
  bool get enChino => this == escritura || this == hueco;

  /// No hay opciones: se escribe ([PreguntaExamen.bien] o [PreguntaExamen.mal]).
  bool get seEscribe => this == ordenar || this == trazar;
}

class PreguntaExamen {
  const PreguntaExamen({
    required this.seccion,
    required this.clase,
    required this.clave,
    required this.chino,
    required this.silabas,
    required this.pinyin,
    required this.significado,
    this.opciones = const [],
    this.correcta = bien,
    this.enunciado = '',
    this.armar,
    this.caracter = '',
  });

  /// Lo que se anota al contestar una de las que se escriben.
  static const bien = 0, mal = 1;

  /// Una pregunta de palabras: [p] trae la palabra y sus opciones.
  factory PreguntaExamen.dePalabra(SeccionExamen seccion, ClasePregunta clase, Palabra objetivo, List<Palabra> opciones,
          {bool breve = false}) =>
      PreguntaExamen(
        seccion: seccion,
        clase: clase,
        clave: 'palabra:${objetivo.palabra}',
        chino: objetivo.palabra,
        silabas: objetivo.silabas,
        pinyin: objetivo.pinyin,
        significado: breve ? objetivo.breve : objetivo.significado,
        opciones: [
          for (final o in opciones) clase.enChino ? o.palabra : (breve ? o.breve : o.significado),
        ],
        correcta: opciones.indexOf(objetivo),
      );

  final SeccionExamen seccion;
  final ClasePregunta clase;

  /// Lo que se pregunta: 'palabra:好', 'oracion:12' o 'lectura:201:3' (nada
  /// sale dos veces).
  final String clave;

  /// Lo que suena o se lee, completo.
  final String chino;
  final List<String> silabas;
  final String pinyin;
  final String significado;

  final List<String> opciones;
  final int correcta;

  /// verdad: la traducción que se propone. hueco y trazar: la oración con su
  /// hueco. texto: la pregunta.
  final String enunciado;

  /// ordenar: sus fichas.
  final ArmarFrase? armar;

  /// trazar: el que falta.
  final String caracter;

  bool get suena => seccion == SeccionExamen.escucha;
}

/// Cuántas preguntas y cuánto tiempo.
class FormatoExamen {
  const FormatoExamen({
    required this.escucha,
    required this.lectura,
    required this.minutos,
    this.escritura = 0,
    this.textosOidos = 0,
    this.textosLeidos = 0,
    this.preguntasPorTexto = 2,
    this.conParrafo = false,
  });

  final int escucha, lectura, escritura, minutos;

  /// Cuántos textos, con [preguntasPorTexto] cada uno, hay dentro de la
  /// escucha y de la lectura.
  final int textosOidos, textosLeidos, preguntasPorTexto;

  /// Al terminar propone escribir un párrafo, que no cuenta.
  final bool conParrafo;

  int get total => escucha + lectura + escritura;
}

class Examen {
  Examen._();

  static const tipo = 'examen';
  static const porSeccion = 10;
  static const minutosSimulacro = 12;
  static const aprobado = 60;

  /// El examen nuevo, por nivel (los que ya tienen su camino).
  static const formatosNuevos = {
    1: FormatoExamen(escucha: 20, lectura: 20, minutos: 32),
    2: FormatoExamen(escucha: 25, lectura: 25, escritura: 10, textosOidos: 2, textosLeidos: 3, minutos: 55),
    3: FormatoExamen(escucha: 30, lectura: 30, escritura: 10, textosOidos: 3, textosLeidos: 4, minutos: 78),
    4: FormatoExamen(
        escucha: 32, lectura: 32, escritura: 6, //
        textosOidos: 4, textosLeidos: 5, preguntasPorTexto: 3, minutos: 75, conParrafo: true),
    5: FormatoExamen(
        escucha: 35, lectura: 35, //
        textosOidos: 5, textosLeidos: 6, preguntasPorTexto: 3, minutos: 60, conParrafo: true),
    6: FormatoExamen(
        escucha: 40, lectura: 40, //
        textosOidos: 6, textosLeidos: 8, preguntasPorTexto: 3, minutos: 70, conParrafo: true),
  };

  static int preguntasDe(int nivel) => formatosNuevos[nivel]?.total ?? porSeccion * 3;
  static int minutosDe(int nivel) => formatosNuevos[nivel]?.minutos ?? minutosSimulacro;

  /// Preguntas por nivel en la ubicación y cuántas hay que acertar para pasar.
  static const preguntasUbicacion = 5;
  static const aciertosParaPasar = 4;

  static String elementoSimulacro(int nivel) => 'simulacro:$nivel';
  static const elementoUbicacion = 'ubicacion';

  static PreguntaExamen _porSignificado(SeccionExamen seccion, Palabra p, List<Palabra> todas, Random azar) =>
      PreguntaExamen.dePalabra(seccion, ClasePregunta.palabra, p,
          PreguntaOpciones.armar(p, todas, azar, porSignificado: true).opciones);

  /// El simulacro de antes, con [conAudio] (palabras del nivel con grabación) y
  /// [todas] (palabras del nivel, para lectura, caracteres y distractores).
  /// Ninguna palabra se pregunta dos veces.
  static List<PreguntaExamen> simulacro(List<Palabra> conAudio, List<Palabra> todas, Random azar,
      {int porSeccion = porSeccion}) {
    final tomar = _SinRepetir<Palabra>(azar, (p) => p.id);
    return [
      for (final p in tomar(conAudio, porSeccion)) _porSignificado(SeccionExamen.escucha, p, todas, azar),
      for (final p in tomar(todas, porSeccion)) _porSignificado(SeccionExamen.lectura, p, todas, azar),
      for (final p in tomar(todas, porSeccion))
        PreguntaExamen.dePalabra(
            SeccionExamen.caracteres, ClasePregunta.escritura, p, PreguntaOpciones.armar(p, todas, azar).opciones),
    ];
  }

  /// El simulacro del examen nuevo, con las [palabras], [oraciones] y [textos]
  /// del camino de ese nivel, y los caracteres que ya se escriben a mano
  /// ([aMano]). De cada sección, quitando los textos, un cuarto son palabras;
  /// lo demás, oraciones (y en lectura, otro cuarto de caracteres).
  static List<PreguntaExamen> simulacroNuevo(
      FormatoExamen formato, List<Palabra> palabras, List<OracionCamino> oraciones, Random azar,
      {List<LecturaCamino> textos = const [], Set<String> aMano = const {}}) {
    final preguntables = [for (final p in palabras) if (!p.esParticula) p];
    final tomarPalabras = _SinRepetir<Palabra>(azar, (p) => p.id);
    // Dos oraciones iguales (你好！) cuentan como una.
    final tomarOraciones = _SinRepetir<OracionCamino>(azar, (o) => o.chino);
    // De una sola palabra (谢谢！) ya preguntan las palabras.
    final largas = [for (final o in oraciones) if (o.palabras.length >= 3) o];

    PreguntaExamen dePalabra(SeccionExamen s, TipoPregunta tipo, Palabra p) => PreguntaExamen.dePalabra(
        s,
        tipo.opcionesSonSignificados ? ClasePregunta.palabra : ClasePregunta.escritura,
        p,
        PreguntaCamino.armar(tipo, p, [...palabras]..shuffle(azar), azar).opciones,
        breve: true);

    final tomarTextos = _SinRepetir<LecturaCamino>(azar, (l) => l.unidad);
    List<PreguntaExamen> deTextos(SeccionExamen s, int cuantos) => [
          for (final l in tomarTextos(textos, cuantos))
            for (final p in l.preguntas.take(formato.preguntasPorTexto)) _texto(s, l, p, azar),
        ];
    final oidos = deTextos(SeccionExamen.escucha, formato.textosOidos);
    final leidos = deTextos(SeccionExamen.lectura, formato.textosLeidos);

    // Escucha: un cuarto de palabras, un cuarto de «¿es cierto?» y la mitad de
    // traducciones.
    final sueltasE = formato.escucha - oidos.length, cuartoE = sueltasE ~/ 4;
    final sueltasL = formato.lectura - leidos.length, cuartoL = sueltasL ~/ 4;
    return [
      for (final p in tomarPalabras([for (final p in preguntables) if (p.audio) p], cuartoE))
        dePalabra(SeccionExamen.escucha, TipoPregunta.oir, p),
      for (final o in tomarOraciones(largas, cuartoE)) _verdad(o, oraciones, azar),
      for (final o in tomarOraciones(largas, sueltasE - 2 * cuartoE))
        _traduccion(SeccionExamen.escucha, o, oraciones, azar),
      ...oidos,
      for (final p in tomarPalabras(preguntables, cuartoL)) dePalabra(SeccionExamen.lectura, TipoPregunta.leer, p),
      for (final p in tomarPalabras(preguntables, cuartoL)) dePalabra(SeccionExamen.lectura, TipoPregunta.escoger, p),
      for (final o in tomarOraciones(largas, cuartoL)) _traduccion(SeccionExamen.lectura, o, oraciones, azar),
      ..._huecos(tomarOraciones, largas, palabras, azar).take(sueltasL - 3 * cuartoL),
      ...leidos,
      for (final o in tomarOraciones([for (final o in largas) if (o.palabras.length >= 4) o], formato.escritura ~/ 2))
        _ordenar(o, azar),
      ..._trazar(tomarOraciones, largas, aMano, azar).take(formato.escritura - formato.escritura ~/ 2),
    ];
  }

  static PreguntaExamen _texto(SeccionExamen seccion, LecturaCamino l, PreguntaComprension p, Random azar) {
    final q = LecturaCamino.revuelta(p, azar);
    return PreguntaExamen(
      seccion: seccion,
      clase: ClasePregunta.texto,
      clave: 'lectura:${l.unidad}:${p.id}',
      chino: l.chino,
      silabas: l.silabas,
      pinyin: l.pinyin,
      significado: l.traduccion,
      enunciado: q.pregunta,
      opciones: q.opciones,
      correcta: q.correcta,
    );
  }

  static PreguntaExamen _ordenar(OracionCamino o, Random azar) => PreguntaExamen(
        seccion: SeccionExamen.escritura,
        clase: ClasePregunta.ordenar,
        clave: 'oracion:${o.id}',
        chino: o.chino,
        silabas: o.silabas,
        pinyin: o.pinyin,
        significado: o.traduccion,
        armar: ArmarFrase.armar(o, const [], azar, sobrantes: 0),
      );

  /// Oraciones a las que les falta un carácter de los que se escriben a mano
  /// ([aMano]), cada uno una vez.
  static Iterable<PreguntaExamen> _trazar(
      _SinRepetir<OracionCamino> tomar, List<OracionCamino> oraciones, Set<String> aMano, Random azar) sync* {
    final usados = <String>{};
    for (final o in tomar(oraciones, oraciones.length)) {
      final caben = [
        for (var i = 0; i < o.chino.length; i++)
          if (aMano.contains(o.chino[i]) && !usados.contains(o.chino[i]) && o.chino[i].allMatches(o.chino).length == 1) i,
      ];
      if (caben.isEmpty) continue;
      final i = caben[azar.nextInt(caben.length)];
      usados.add(o.chino[i]);
      yield PreguntaExamen(
        seccion: SeccionExamen.escritura,
        clase: ClasePregunta.trazar,
        clave: 'oracion:${o.id}',
        chino: o.chino,
        silabas: o.silabas,
        pinyin: o.pinyin,
        significado: o.traduccion,
        enunciado: '${o.chino.substring(0, i)}（${o.silabas[i]}）${o.chino.substring(i + 1)}',
        caracter: o.chino[i],
      );
    }
  }

  /// Un dibujo a mano está bien si el carácter que se pedía queda entre los
  /// tres más parecidos ([Reconocedor.buscar]): no se castiga la letra, y los
  /// casi iguales (未, 末) se dan por buenos.
  static const parecidosQueValen = 3;

  /// Para comparar traducciones: sin signos ni mayúsculas.
  static String _simple(String texto) => texto.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), '').trim();

  /// Traducciones de otras oraciones, las de largo más parecido primero (que no
  /// se adivine por el tamaño).
  static List<String> _otrasTraducciones(OracionCamino o, List<OracionCamino> oraciones, Random azar, int cuantas) {
    final otras = [...oraciones]..shuffle(azar);
    otras.sort((a, b) =>
        (a.traduccion.length - o.traduccion.length).abs() ~/ 6 - (b.traduccion.length - o.traduccion.length).abs() ~/ 6);
    final vistas = {_simple(o.traduccion)};
    return [
      for (final x in otras)
        if (x.chino != o.chino && vistas.add(_simple(x.traduccion))) x.traduccion,
    ].take(cuantas).toList();
  }

  static PreguntaExamen _traduccion(SeccionExamen seccion, OracionCamino o, List<OracionCamino> oraciones, Random azar) {
    final opciones = [o.traduccion, ..._otrasTraducciones(o, oraciones, azar, 3)]..shuffle(azar);
    return PreguntaExamen(
      seccion: seccion,
      clase: ClasePregunta.frase,
      clave: 'oracion:${o.id}',
      chino: o.chino,
      silabas: o.silabas,
      pinyin: o.pinyin,
      significado: o.traduccion,
      opciones: opciones,
      correcta: opciones.indexOf(o.traduccion),
    );
  }

  static PreguntaExamen _verdad(OracionCamino o, List<OracionCamino> oraciones, Random azar) {
    final cierta = azar.nextBool();
    return PreguntaExamen(
      seccion: SeccionExamen.escucha,
      clase: ClasePregunta.verdad,
      clave: 'oracion:${o.id}',
      chino: o.chino,
      silabas: o.silabas,
      pinyin: o.pinyin,
      significado: o.traduccion,
      enunciado: cierta ? o.traduccion : _otrasTraducciones(o, oraciones, azar, 1).firstOrNull ?? o.traduccion,
      opciones: [tr('Es cierto'), tr('No es cierto')],
      correcta: cierta ? 0 : 1,
    );
  }

  /// Oraciones con un hueco (una palabra suya que esté en [palabras]). La
  /// traducción se ve: así solo una opción es correcta.
  static Iterable<PreguntaExamen> _huecos(
      _SinRepetir<OracionCamino> tomar, List<OracionCamino> oraciones, List<Palabra> palabras, Random azar) sync* {
    final porTexto = {for (final p in palabras) if (!p.esParticula) p.palabra: p};
    for (final o in tomar(oraciones, oraciones.length)) {
      final caben = [
        for (final x in o.palabras)
          if (porTexto[x.chino] case final p? when x.chino.allMatches(o.chino).length == 1) p,
      ];
      if (caben.isEmpty) continue;
      final p = caben[azar.nextInt(caben.length)];
      final suyas = {for (final x in o.palabras) x.chino};
      final otras = [for (final x in palabras) if (!suyas.contains(x.palabra)) x]..shuffle(azar);
      final opciones = PreguntaCamino.armar(TipoPregunta.escoger, p, otras, azar).opciones;
      yield PreguntaExamen(
        seccion: SeccionExamen.lectura,
        clase: ClasePregunta.hueco,
        clave: 'oracion:${o.id}',
        chino: o.chino,
        silabas: o.silabas,
        pinyin: o.pinyin,
        significado: o.traduccion,
        enunciado: o.chino.replaceFirst(p.palabra, ' ＿＿ '),
        opciones: [for (final x in opciones) x.palabra],
        correcta: opciones.indexOf(p),
      );
    }
  }

  /// Las preguntas de un nivel en la ubicación: 3 de lectura y 2 de escucha.
  static List<PreguntaExamen> ubicacion(List<Palabra> conAudio, List<Palabra> todas, Random azar) {
    final tomar = _SinRepetir<Palabra>(azar, (p) => p.id);
    return [
      for (final p in tomar(todas, 3)) _porSignificado(SeccionExamen.lectura, p, todas, azar),
      for (final p in tomar(conAudio, 2)) _porSignificado(SeccionExamen.escucha, p, todas, azar),
    ];
  }

  /// Calificación de 0 a 100.
  static int calificacion(int aciertos, int total) => total == 0 ? 0 : (aciertos * 100 / total).round();

  /// Nivel sugerido por la ubicación: el primero que no pasaste (o 7 si
  /// pasaste todos). [aciertosPorNivel]: aciertos de cada nivel presentado,
  /// en orden desde HSK 1.
  static int nivelSugerido(List<int> aciertosPorNivel) {
    for (var i = 0; i < aciertosPorNivel.length; i++) {
      if (aciertosPorNivel[i] < aciertosParaPasar) return i + 1;
    }
    return min(aciertosPorNivel.length + 1, 7);
  }
}

/// Saca al azar sin repetir (por [clave]) entre una tanda y otra.
class _SinRepetir<T> {
  _SinRepetir(this.azar, this.clave);

  final Random azar;
  final Object Function(T) clave;
  final _usadas = <Object>{};

  Iterable<T> call(List<T> de, int cuantos) sync* {
    var n = 0;
    for (final x in [...de]..shuffle(azar)) {
      if (n >= cuantos) return;
      if (!_usadas.add(clave(x))) continue;
      n++;
      yield x;
    }
  }
}
