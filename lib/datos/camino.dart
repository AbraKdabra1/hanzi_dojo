// ─────────────────────────────────────────────────────────────────────────────
// camino.dart — El camino: unidades cortas, una tras otra
//
// Una rama de ciruelo con un botón por unidad; al aprobar su prueba, la flor
// se abre. El orden está pensado, pero nada tiene candado: se puede entrar a
// cualquier unidad, y saltarla si apruebas su prueba.
//
//   Unidad     → una flor de la rama y lo que llevas de ella.
//   PasoUnidad → los pasos: oír, palabras, armar, escribir, decir, leer (desde
//                HSK 2) y la prueba.
//   Camino     → todas, y cuál sigue.
//   ContenidoUnidad → lo que se aprende en una; armarPaso y armarPrueba lo
//                vuelven las fichas de cada paso.
//   Guion      → para practicar con otra persona, al terminar cada nivel.
//
// Las unidades se escriben en herramientas_datos/fuentes/camino/ y las arma
// herramientas_datos/camino.py. Las consultas están en repositorio_camino.dart;
// las pantallas, en screens/pestana_camino.dart, pantalla_unidad.dart y
// pantalla_paso.dart. Aquí todo es cálculo puro, para poder probarlo.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import '../idioma.dart';
import 'frases.dart';
import 'modelos.dart';
import 'practica.dart';

/// Los pasos de una unidad, en orden. El [bit] es como se guardan: no cambia.
enum PasoUnidad {
  oir(1, '听'),
  palabras(2, '字'),
  armar(4, '句'),
  escribir(8, '写'),
  decir(16, '说'),
  leer(64, '读'),
  prueba(32, '考');

  const PasoUnidad(this.bit, this.hanzi);

  final int bit;
  final String hanzi;

  String get nombre => switch (this) {
        oir => tr('Oír'),
        palabras => tr('Palabras'),
        armar => tr('Armar'),
        escribir => tr('Escribir'),
        decir => tr('Decir'),
        leer => tr('Leer'),
        prueba => tr('Prueba'),
      };

  String detalleEn(Unidad u) => switch (this) {
        oir => tr('Un diálogo corto y de qué hablan'),
        palabras => tr('Palabras nuevas, poco a poco'),
        armar => tr('Gramática y oraciones'),
        escribir when u.nivel >= nivelConTeclado => tr('A mano y con el teclado'),
        escribir => tr('Algunos caracteres, a mano'),
        decir => tr('El diálogo en voz alta'),
        leer when u.nivel >= nivelConParrafo => tr('Oír, leer y escribir un texto'),
        leer => tr('Un texto corto y sus preguntas'),
        prueba => tr('Diez preguntas para abrir la flor'),
      };
}

/// Desde este nivel también se escribe con el teclado, como en el examen.
const nivelConTeclado = 2;

/// Y desde este, el texto de la unidad se oye antes de leerlo y al final se
/// escribe un párrafo propio.
const nivelConParrafo = 4;

class Unidad {
  const Unidad({
    required this.id,
    required this.nivel,
    required this.numero,
    required this.caracter,
    required this.tituloEs,
    required this.tituloEn,
    required this.metaEs,
    required this.metaEn,
    this.conLectura = false,
    this.pasos = 0,
    this.terminada = false,
    this.saltada = false,
    this.ultimaVez,
    this.yaSabida = false,
    this.recuerdo,
  });

  /// Número fijo: nivel × 100 + número (103 = la 3 de HSK 1).
  final int id;
  final int nivel;

  /// Posición dentro de su nivel: 1, 2, 3…
  final int numero;

  /// El que la representa.
  final String caracter;
  final String tituloEs, tituloEn, metaEs, metaEn;

  /// Trae un texto para leer.
  final bool conLectura;

  /// Los pasos terminados (un bit cada uno).
  final int pasos;

  /// Aprobaste su prueba.
  final bool terminada;

  /// …sin haberla cursado.
  final bool saltada;
  final DateTime? ultimaVez;

  /// Es de un nivel más bajo que el tuyo (el examen de ubicación).
  final bool yaSabida;

  /// Qué tan probable es que recuerdes sus palabras hoy, de 0 a 1 (null: aún
  /// no practicas ninguna).
  final double? recuerdo;

  /// Por debajo de esto se le cae un pétalo. Quien repasa cuando toca anda
  /// siempre por encima de 0.9.
  static const recuerdoMinimo = 0.85;

  String get titulo => Idioma.ingles ? tituloEn : tituloEs;

  /// Lo que podrás hacer al terminarla.
  String get meta => Idioma.ingles ? metaEn : metaEs;

  bool hecho(PasoUnidad p) => pasos & p.bit != 0;

  /// Los pasos que tiene, en orden.
  List<PasoUnidad> get susPasos => [for (final p in PasoUnidad.values) if (p != PasoUnidad.leer || conLectura) p];

  int get hechos => susPasos.where(hecho).length;

  /// La flor está abierta.
  bool get abierta => terminada || yaSabida;

  /// La empezaste y no la has terminado.
  bool get aMedias => !abierta && pasos != 0;

  /// Se te está olvidando: conviene repasar sus palabras.
  bool get olvidandose => terminada && (recuerdo ?? 1) < recuerdoMinimo;

  /// El paso que sigue (null: ya los hiciste todos).
  PasoUnidad? get siguiente => susPasos.where((p) => !hecho(p)).firstOrNull;
}

class Camino {
  const Camino(this.unidades);

  /// En orden: por nivel y número.
  final List<Unidad> unidades;

  /// La unidad que toca (null: están todas): la que dejaste a medias; si no
  /// hay, la siguiente de la última que terminaste, y si no, la primera que
  /// falte.
  Unidad? get actual {
    int cuando(Unidad u) => u.ultimaVez?.millisecondsSinceEpoch ?? 0;
    Unidad? reciente(Iterable<Unidad> lista) =>
        lista.isEmpty ? null : lista.reduce((a, b) => cuando(b) > cuando(a) ? b : a);

    final aMedias = reciente(unidades.where((u) => u.aMedias));
    if (aMedias != null) return aMedias;
    final ultima = reciente(unidades.where((u) => u.terminada));
    final desde = ultima == null ? 0 : unidades.indexOf(ultima) + 1;
    return unidades.skip(desde).where((u) => !u.abierta).firstOrNull ??
        unidades.where((u) => !u.abierta).firstOrNull;
  }

  int get abiertas => unidades.where((u) => u.abierta).length;

  List<int> get niveles => {for (final u in unidades) u.nivel}.toList();

  List<Unidad> delNivel(int nivel) => [for (final u in unidades) if (u.nivel == nivel) u];
}

// ═══════════════════════════════════════════════════════════════════════════
// Lo que se aprende en una unidad
// ═══════════════════════════════════════════════════════════════════════════

/// Una oración del camino: un ejemplo de gramática, una línea del diálogo o
/// una parte de la lectura.
class OracionCamino extends Oracion {
  const OracionCamino({
    required super.id,
    required super.chino,
    required super.pinyin,
    required super.silabas,
    required super.palabras,
    required super.espanol,
    required super.ingles,
    this.quien = '',
    this.quienPinyin = '',
  });

  /// Quién la dice, si es del diálogo (小高).
  final String quien;
  final String quienPinyin;

  factory OracionCamino.desdeFila(Map<String, Object?> f) => OracionCamino(
        id: f['id'] as int,
        chino: f['chino'] as String,
        pinyin: f['pinyin'] as String,
        silabas: Oracion.leerSilabas(f['silabas']),
        palabras: Oracion.leerPalabras(f['palabras']),
        espanol: f['espanol'] as String,
        ingles: f['ingles'] as String,
        quien: f['quien'] as String? ?? '',
        quienPinyin: f['quien_pinyin'] as String? ?? '',
      );
}

/// Una explicación de gramática con sus ejemplos.
class PuntoGramatica {
  const PuntoGramatica({
    required this.estructuraEs,
    required this.estructuraEn,
    required this.tituloEs,
    required this.tituloEn,
    required this.explicacionEs,
    required this.explicacionEn,
    required this.ejemplos,
  });

  /// «A 是 B».
  final String estructuraEs, estructuraEn;
  final String tituloEs, tituloEn;
  final String explicacionEs, explicacionEn;
  final List<OracionCamino> ejemplos;

  String get estructura => Idioma.ingles ? estructuraEn : estructuraEs;
  String get titulo => Idioma.ingles ? tituloEn : tituloEs;
  String get explicacion => Idioma.ingles ? explicacionEn : explicacionEs;
}

/// Una situación para hablar con otra persona. Cada papel sabe algo que el
/// otro no, para que haya que preguntar de verdad.
class Guion {
  const Guion({
    required this.id,
    required this.nivel,
    required this.caracter,
    required this.titulo,
    required this.escena,
    required this.papeles,
    this.practicado = false,
  });

  final int id;
  final int nivel;
  final String caracter;
  final String titulo;
  final String escena;

  /// Son dos.
  final List<PapelGuion> papeles;

  /// Ya lo hiciste con alguien.
  final bool practicado;
}

/// Uno de los dos papeles de un [Guion].
class PapelGuion {
  const PapelGuion({required this.quien, required this.metas, required this.frases});

  final String quien;

  /// Lo que tiene que lograr en la plática, con los datos que solo él sabe.
  final List<String> metas;

  /// Por si se atora.
  final List<OracionCamino> frases;
}

/// Lo que se pide escribir al final de una unidad. La app no lo califica: se
/// compara con el texto de la unidad, que habla de lo mismo.
class ParrafoCamino {
  const ParrafoCamino({required this.consigna, required this.palabras, required this.largo});

  final String consigna;

  /// Palabras de la unidad que conviene usar.
  final List<String> palabras;

  /// Unos cuántos caracteres.
  final int largo;

  static const _largos = {4: 60, 5: 100, 6: 150};
  static int largoDe(int nivel) => _largos[nivel] ?? 60;

  /// Las de [palabras] que ya aparecen en [texto].
  Set<String> usadas(String texto) => {for (final p in palabras) if (texto.contains(p)) p};
}

/// Un texto corto con sus preguntas.
class LecturaCamino {
  const LecturaCamino({
    required this.unidad,
    required this.titulo,
    required this.oraciones,
    required this.preguntas,
    this.parrafo,
  });

  final int unidad;
  final String titulo;
  final List<OracionCamino> oraciones;

  /// La primera opción de cada una es la correcta: ver [revuelta].
  final List<PreguntaComprension> preguntas;

  /// Lo que se escribe después de leerlo (null antes de HSK 4).
  final ParrafoCamino? parrafo;

  /// Todo seguido.
  String get chino => oraciones.map((o) => o.chino).join();
  String get pinyin => oraciones.map((o) => o.pinyin).join(' ');
  String get traduccion => oraciones.map((o) => o.traduccion).join(' ');
  List<String> get silabas => [for (final o in oraciones) ...o.silabas];

  /// [p] con sus opciones en otro orden.
  static PreguntaComprension revuelta(PreguntaComprension p, Random azar) {
    final orden = [for (var i = 0; i < p.opcionesEs.length; i++) i]..shuffle(azar);
    return PreguntaComprension(
      id: p.id,
      preguntaEs: p.preguntaEs,
      preguntaEn: p.preguntaEn,
      opcionesEs: [for (final i in orden) p.opcionesEs[i]],
      opcionesEn: [for (final i in orden) p.opcionesEn[i]],
      correcta: orden.indexOf(p.correcta),
    );
  }
}

class ContenidoUnidad {
  const ContenidoUnidad({
    required this.nivel,
    required this.palabras,
    required this.anteriores,
    required this.gramatica,
    required this.dialogo,
    required this.tituloDialogo,
    required this.caracteres,
    this.lectura,
  });

  final int nivel;
  final List<Palabra> palabras;

  /// Las de unidades anteriores: para los distractores.
  final List<Palabra> anteriores;
  final List<PuntoGramatica> gramatica;
  final List<OracionCamino> dialogo;
  final String tituloDialogo;

  /// Los que se escriben a mano.
  final List<Caracter> caracteres;

  /// null en HSK 1.
  final LecturaCamino? lectura;

  List<OracionCamino> get ejemplos => [for (final g in gramatica) ...g.ejemplos];

  List<OracionCamino> get oraciones => [...ejemplos, ...dialogo];
}

// ═══════════════════════════════════════════════════════════════════════════
// Preguntas
// ═══════════════════════════════════════════════════════════════════════════

/// Qué se ve (o suena) y qué se elige.
enum TipoPregunta {
  /// Suena la palabra → qué significa.
  oir,

  /// Se ve la palabra → qué significa.
  leer,

  /// Se ve el significado → cómo se escribe.
  escoger,

  /// Suena la palabra → cómo se escribe.
  dictado;

  bool get suena => this == oir || this == dictado;
  bool get opcionesSonSignificados => this == oir || this == leer;
}

class PreguntaCamino {
  const PreguntaCamino(this.tipo, this.objetivo, this.opciones);

  final TipoPregunta tipo;
  final Palabra objetivo;
  final List<Palabra> opciones;

  int get correcta => opciones.indexOf(objetivo);

  /// Lo primero de una glosa: «ser, estar» y «ser (de)» empiezan igual y, una
  /// junto a la otra, las dos parecerían correctas.
  static String claveGlosa(String glosa) => glosa.split(RegExp('[,;(]')).first.trim().toLowerCase();

  /// [objetivo] y tres más de [otras], las primeras de preferencia (las de su
  /// unidad van delante). Nunca dos con el mismo sonido, el mismo texto o una
  /// glosa que empiece igual.
  static PreguntaCamino armar(TipoPregunta tipo, Palabra objetivo, List<Palabra> otras, Random azar,
      {int cantidad = 4}) {
    final elegidas = [objetivo];
    final glosas = {claveGlosa(objetivo.breve)};
    final sonidos = {objetivo.claves.join(' ')};
    for (final p in otras) {
      if (elegidas.length >= cantidad) break;
      if (p.esParticula || p.palabra == objetivo.palabra) continue;
      final glosa = claveGlosa(p.breve), sonido = p.claves.join(' ');
      if (glosas.contains(glosa) || sonidos.contains(sonido)) continue;
      glosas.add(glosa);
      sonidos.add(sonido);
      elegidas.add(p);
    }
    return PreguntaCamino(tipo, objetivo, elegidas..shuffle(azar));
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Las fichas de cada paso
// ═══════════════════════════════════════════════════════════════════════════

/// Una pantalla de un paso. Las que se contestan ([sePregunta]) vuelven a
/// salir si fallas.
sealed class Ficha {
  const Ficha();

  bool get sePregunta => false;
}

/// El diálogo completo, para oírlo.
class FichaDialogo extends Ficha {
  const FichaDialogo();
}

/// Una palabra nueva, con todo a la vista.
class FichaPalabra extends Ficha {
  const FichaPalabra(this.palabra);
  final Palabra palabra;
}

class FichaPregunta extends Ficha {
  const FichaPregunta(this.pregunta, {this.registra = false});
  final PreguntaCamino pregunta;

  /// Con esta respuesta la palabra entra a tus repasos.
  final bool registra;

  @override
  bool get sePregunta => true;
}

class FichaGramatica extends Ficha {
  const FichaGramatica(this.punto);
  final PuntoGramatica punto;
}

/// Una oración: oírla y elegir qué significa, o armarla con fichas.
class FichaOracion extends Ficha {
  const FichaOracion(this.oracion, {required this.armar, required this.otras});
  final OracionCamino oracion;
  final bool armar;

  /// De aquí salen los distractores.
  final List<OracionCamino> otras;

  @override
  bool get sePregunta => true;
}

/// Un carácter a mano. [conocer]: la primera vez se copia y no se califica.
class FichaEscribir extends Ficha {
  const FichaEscribir(this.caracter, {this.conocer = false});
  final Caracter caracter;
  final bool conocer;

  @override
  bool get sePregunta => !conocer;
}

/// Una oración que se oye y se escribe con el teclado.
class FichaTeclado extends Ficha {
  const FichaTeclado(this.oracion, this.otras);
  final OracionCamino oracion;

  /// Para armarla con fichas, si el teléfono no tiene teclado chino.
  final List<OracionCamino> otras;

  @override
  bool get sePregunta => true;
}

/// El texto de la unidad, para leerlo con calma o, con [soloOir], para oírlo
/// sin verlo.
class FichaLectura extends Ficha {
  const FichaLectura(this.lectura, {this.soloOir = false});
  final LecturaCamino lectura;
  final bool soloOir;
}

/// Una pregunta sobre el texto, que sigue a la vista. [oida]: aún no se lee, y
/// en su lugar se puede volver a oír.
class FichaComprension extends Ficha {
  const FichaComprension(this.lectura, this.pregunta, {this.oida = false});
  final LecturaCamino lectura;
  final PreguntaComprension pregunta;
  final bool oida;

  @override
  bool get sePregunta => true;
}

/// Escribir un párrafo sobre lo que se leyó.
class FichaParrafo extends Ficha {
  const FichaParrafo(this.lectura, this.parrafo);

  /// El modelo.
  final LecturaCamino lectura;
  final ParrafoCamino parrafo;
}

/// El diálogo, para decir tu parte en voz alta.
class FichaDecir extends Ficha {
  const FichaDecir(this.papel);

  /// A quién le toca decir (null: todas las líneas).
  final String? papel;
}

/// Cuántas palabras nuevas se enseñan antes de preguntarlas.
const palabrasPorTanda = 4;

/// Cuántas oraciones se escriben con el teclado en cada unidad.
const oracionesConTeclado = 3;

/// Preguntas de la prueba y cuántas hay que acertar.
const preguntasDePrueba = 10;
const aciertosDePrueba = 8;

List<T> _alAzar<T>(Iterable<T> lista, Random azar) => lista.toList()..shuffle(azar);

/// Las fichas de [paso], en orden.
List<Ficha> armarPaso(PasoUnidad paso, ContenidoUnidad u, Random azar) => switch (paso) {
      PasoUnidad.oir => _oir(u, azar),
      PasoUnidad.palabras => _palabras(u, azar),
      PasoUnidad.armar => _armar(u, azar),
      PasoUnidad.escribir => _escribir(u, azar),
      PasoUnidad.decir => [for (final quien in _papeles(u)) FichaDecir(quien)],
      PasoUnidad.leer => _leer(u, azar),
      PasoUnidad.prueba => armarPrueba(u, azar),
    };

/// Se oye el diálogo y luego algunas de sus líneas: ¿qué dijeron?
List<Ficha> _oir(ContenidoUnidad u, Random azar) {
  // Las muy cortas («¡Hola!») se repiten y se adivinan: primero las demás.
  final lineas = _alAzar({for (final l in u.dialogo) l.chino: l}.values, azar)
    ..sort((a, b) => (a.palabras.length < 3 ? 1 : 0) - (b.palabras.length < 3 ? 1 : 0));
  return [
    const FichaDialogo(),
    for (final l in lineas.take(4)) FichaOracion(l, armar: false, otras: u.dialogo),
  ];
}

/// De pocas en pocas: se enseñan, y enseguida se preguntan dos veces (leerlas,
/// y luego oírlas o escogerlas). Las que ya estudiabas solo se preguntan.
List<Ficha> _palabras(ContenidoUnidad u, Random azar) {
  bool sabida(Palabra p) => (p.progreso?.vecesVisto ?? 0) > 0;
  final fichas = <Ficha>[];
  for (var i = 0, fin = 0; i < u.palabras.length; i = fin) {
    fin = min(i + palabrasPorTanda, u.palabras.length);
    if (u.palabras.length - fin == 1) fin++; // que no quede una sola al final
    final tanda = u.palabras.sublist(i, fin);
    fichas.addAll([for (final p in tanda) if (!sabida(p)) FichaPalabra(p)]);
    final preguntables = [for (final p in tanda) if (!p.esParticula) p];
    // Los distractores: primero lo que ya se vio de esta unidad.
    List<Palabra> otras() => [
          ..._alAzar(u.palabras.take(fin), azar),
          ..._alAzar(u.anteriores, azar),
          ..._alAzar(u.palabras.skip(fin), azar),
        ];
    fichas.addAll([
      for (final p in _alAzar(preguntables, azar))
        FichaPregunta(PreguntaCamino.armar(TipoPregunta.leer, p, otras(), azar), registra: true),
      for (final (k, p) in _alAzar(preguntables.where((p) => !sabida(p)), azar).indexed)
        FichaPregunta(PreguntaCamino.armar(k.isEven ? TipoPregunta.escoger : TipoPregunta.oir, p, otras(), azar)),
    ]);
  }
  return fichas;
}

/// Cada punto: la explicación y dos de sus ejemplos con fichas (el otro queda
/// para la prueba).
List<Ficha> _armar(ContenidoUnidad u, Random azar) => [
      for (final g in u.gramatica) ...[
        FichaGramatica(g),
        for (final o in _alAzar(g.ejemplos, azar).take(2)) FichaOracion(o, armar: true, otras: u.ejemplos),
      ],
    ];

/// Primero se copian todos; después se preguntan. Los que ya escribías solo
/// se preguntan. Desde HSK 2, además, tres oraciones con el teclado.
List<Ficha> _escribir(ContenidoUnidad u, Random azar) {
  bool sabido(Caracter c) => (c.progreso?.vecesVisto ?? 0) > 0;
  final paraTeclear = {for (final o in u.oraciones) if (seTeclea(o, nivel: u.nivel)) o.chino: o}.values;
  return [
    for (final c in u.caracteres) if (!sabido(c)) FichaEscribir(c, conocer: true),
    for (final c in u.caracteres) FichaEscribir(c),
    if (u.nivel >= nivelConTeclado)
      for (final o in _alAzar(paraTeclear, azar).take(oracionesConTeclado)) FichaTeclado(o, u.oraciones),
  ];
}

/// Ni tan corta que no enseñe ni tan larga que se olvide al escribirla.
/// Hasta HSK 4, ocho palabras; después las oraciones ya son más largas.
bool seTeclea(Oracion o, {int nivel = 1}) =>
    o.palabras.length >= 3 && o.palabras.length <= (nivel < 5 ? 8 : 10);

/// El texto y luego sus preguntas. Desde HSK 4, primero se oye (y una pregunta
/// se contesta de oído), y al final se escribe un párrafo.
List<Ficha> _leer(ContenidoUnidad u, Random azar) => switch (u.lectura) {
      LecturaCamino(:final parrafo?) && final l => [
          FichaLectura(l, soloOir: true),
          FichaComprension(l, LecturaCamino.revuelta(l.preguntas.first, azar), oida: true),
          FichaLectura(l),
          for (final p in l.preguntas.skip(1)) FichaComprension(l, LecturaCamino.revuelta(p, azar)),
          FichaParrafo(l, parrafo),
        ],
      final l? => [
          FichaLectura(l),
          for (final p in l.preguntas) FichaComprension(l, LecturaCamino.revuelta(p, azar)),
        ],
      null => const [],
    };

/// A quién le toca decir en cada vuelta: con dos personas, primero una y
/// luego la otra.
List<String?> _papeles(ContenidoUnidad u) {
  final personas = {for (final l in u.dialogo) l.quien}.toList();
  return personas.length == 2 ? [personas[1], personas[0]] : [null];
}

/// Diez preguntas de todo: seis palabras (oídas, leídas y escogidas) y cuatro
/// oraciones (dos oídas y dos por armar).
List<Ficha> armarPrueba(ContenidoUnidad u, Random azar) {
  const tipos = [
    TipoPregunta.oir, TipoPregunta.leer, TipoPregunta.escoger, //
    TipoPregunta.dictado, TipoPregunta.leer, TipoPregunta.oir,
  ];
  List<Palabra> otras() => [..._alAzar(u.palabras, azar), ..._alAzar(u.anteriores, azar)];
  final palabras = _alAzar(u.palabras.where((p) => !p.esParticula), azar).take(tipos.length).toList();
  // Primero las largas; la unidad 1 casi solo tiene cortas («你好！»).
  final oraciones = (_alAzar({for (final o in u.oraciones) o.chino: o}.values, azar)
        ..sort((a, b) => (a.palabras.length < 3 ? 1 : 0) - (b.palabras.length < 3 ? 1 : 0)))
      .take(preguntasDePrueba - palabras.length)
      .toList();
  return _alAzar([
    for (final (i, p) in palabras.indexed) FichaPregunta(PreguntaCamino.armar(tipos[i], p, otras(), azar)),
    for (final (i, o) in oraciones.indexed) FichaOracion(o, armar: i.isOdd, otras: u.oraciones),
  ], azar);
}
