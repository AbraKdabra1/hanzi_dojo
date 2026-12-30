// ─────────────────────────────────────────────────────────────────────────────
// repositorio_camino.dart — Consultas del camino
//
// Se agregan al Repositorio como extensión. Tablas:
//   c.unidades, c.unidad_palabras, c.unidad_caracteres, c.gramatica,
//   c.oraciones, c.preguntas_lectura, c.guiones y c.guion_frases → el
//   contenido (solo lectura; ver herramientas_datos/camino.py)
//   progreso_unidades → qué pasos hiciste y cuáles terminaste
// Las palabras y los caracteres que se aprenden aquí van a las tablas de
// repaso de siempre: no hay dos calendarios.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../idioma.dart';
import 'camino.dart';
import 'modelos.dart';
import 'practica.dart';
import 'repaso.dart';
import 'repositorio.dart';
import 'repositorio_diario.dart';
import 'repositorio_practica.dart';
import 'sesion_diaria.dart';
import 'srs.dart';

int _segundos(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
DateTime _fecha(int segundos) => DateTime.fromMillisecondsSinceEpoch(segundos * 1000);

extension CaminoRepositorio on Repositorio {
  Database get _bd => base.db;

  /// Cómo se anotan en la tabla ejercicios las respuestas del camino.
  static const tipoEjercicio = 'camino';

  // ═══════════════════════════════════════════════════════════════════════
  // La rama
  // ═══════════════════════════════════════════════════════════════════════

  /// Todas las unidades con lo que llevas de cada una.
  Future<Camino> camino({DateTime? ahora}) async {
    final hoy = ahora ?? DateTime.now();
    final nivel = await nivelDiario();
    final recuerdos = await _recuerdos(hoy);
    final filas = await _bd.rawQuery('''
      SELECT u.*, p.pasos, p.terminada, p.saltada, p.ultima_vez
      FROM c.unidades u LEFT JOIN progreso_unidades p ON p.unidad = u.id
      ORDER BY u.id
    ''');
    return Camino([
      for (final f in filas)
        Unidad(
          id: f['id'] as int,
          nivel: f['nivel'] as int,
          numero: f['numero'] as int,
          caracter: f['caracter'] as String,
          tituloEs: f['titulo_es'] as String,
          tituloEn: f['titulo_en'] as String,
          metaEs: f['meta_es'] as String,
          metaEn: f['meta_en'] as String,
          conLectura: f['lectura_es'] != null,
          pasos: f['pasos'] as int? ?? 0,
          terminada: (f['terminada'] as int? ?? 0) > 0,
          saltada: (f['saltada'] as int? ?? 0) == 1,
          ultimaVez: switch (f['ultima_vez']) { final int t => _fecha(t), _ => null },
          yaSabida: (f['nivel'] as int) < nivel,
          recuerdo: recuerdos[f['id']],
        ),
    ]);
  }

  /// La unidad que toca (null: no queda ninguna de tu nivel).
  Future<Unidad?> unidadActual({DateTime? ahora}) async => (await camino(ahora: ahora)).actual;

  /// Unidad → recuerdo promedio, hoy, de las palabras suyas que practicas.
  Future<Map<int, double>> _recuerdos(DateTime hoy) async {
    final filas = await _bd.rawQuery('''
      SELECT x.unidad_id AS unidad, p.estabilidad AS s, p.ultima_vez AS cuando
      FROM c.unidad_palabras x
      JOIN c.palabras w ON w.id = x.palabra_id
      JOIN progreso_palabras p ON p.palabra = w.palabra
      WHERE p.estabilidad IS NOT NULL
    ''');
    final sumas = <int, (double, int)>{};
    for (final f in filas) {
      final dias = diasEntre(_fecha(f['cuando'] as int), hoy);
      final r = Fsrs.recuerdo(dias < 0 ? 0 : dias, (f['s'] as num).toDouble());
      final (suma, n) = sumas[f['unidad']] ?? (0.0, 0);
      sumas[f['unidad'] as int] = (suma + r, n + 1);
    }
    return {for (final MapEntry(key: u, value: (suma, n)) in sumas.entries) u: suma / n};
  }

  // ═══════════════════════════════════════════════════════════════════════
  // Una unidad
  // ═══════════════════════════════════════════════════════════════════════

  Future<ContenidoUnidad> contenidoDeUnidad(int unidad) async {
    final fila = (await _bd.rawQuery('SELECT * FROM c.unidades WHERE id = ?', [unidad])).first;
    final palabras = await palabrasDeUnidades(unidad, unidad);
    final gramatica = await _bd.rawQuery('SELECT * FROM c.gramatica WHERE unidad_id = ? ORDER BY orden', [unidad]);
    final oraciones = await _bd.rawQuery('SELECT * FROM c.oraciones WHERE unidad_id = ? ORDER BY orden', [unidad]);
    List<OracionCamino> de(int? punto) => [
          for (final o in oraciones)
            if (o['gramatica_id'] == punto && o['lectura'] == 0) OracionCamino.desdeFila(o),
        ];
    final caracteres = await _bd
        .rawQuery('SELECT caracter_id AS id FROM c.unidad_caracteres WHERE unidad_id = ? ORDER BY orden', [unidad]);
    return ContenidoUnidad(
      nivel: fila['nivel'] as int,
      palabras: palabras,
      anteriores: await palabrasDeUnidades(0, unidad - 1),
      gramatica: [
        for (final g in gramatica)
          PuntoGramatica(
            estructuraEs: g['estructura_es'] as String,
            estructuraEn: g['estructura_en'] as String,
            tituloEs: g['titulo_es'] as String,
            tituloEn: g['titulo_en'] as String,
            explicacionEs: g['explicacion_es'] as String,
            explicacionEn: g['explicacion_en'] as String,
            ejemplos: de(g['id'] as int),
          ),
      ],
      dialogo: de(null),
      tituloDialogo: fila[Idioma.ingles ? 'dialogo_en' : 'dialogo_es'] as String,
      caracteres: [for (final c in caracteres) ?await caracter(c['id'] as int)],
      lectura: (await _lecturas('u.id = ?', unidad)).firstOrNull,
    );
  }

  Future<List<LecturaCamino>> _lecturas(String donde, int valor) async {
    final unidades = await _bd
        .rawQuery('SELECT u.* FROM c.unidades u WHERE u.lectura_es IS NOT NULL AND $donde ORDER BY u.id', [valor]);
    final oraciones = await _bd.rawQuery(
        'SELECT o.* FROM c.oraciones o JOIN c.unidades u ON u.id = o.unidad_id WHERE o.lectura = 1 AND $donde ORDER BY o.id',
        [valor]);
    final preguntas = await _bd.rawQuery(
        'SELECT p.*, 0 AS correcta FROM c.preguntas_lectura p JOIN c.unidades u ON u.id = p.unidad_id WHERE $donde '
        'ORDER BY p.id',
        [valor]);
    return [
      for (final u in unidades)
        LecturaCamino(
          unidad: u['id'] as int,
          titulo: u[Idioma.ingles ? 'lectura_en' : 'lectura_es'] as String,
          oraciones: [for (final o in oraciones) if (o['unidad_id'] == u['id']) OracionCamino.desdeFila(o)],
          preguntas: [for (final p in preguntas) if (p['unidad_id'] == u['id']) PreguntaComprension.desdeFila(p)],
          parrafo: switch (u[Idioma.ingles ? 'parrafo_en' : 'parrafo_es']) {
            final String consigna => ParrafoCamino(
                consigna: consigna,
                palabras: (u['parrafo_palabras'] as String).split(' '),
                largo: ParrafoCamino.largoDe(u['nivel'] as int),
              ),
            _ => null,
          },
        ),
    ];
  }

  /// Los textos de un nivel (para el simulacro).
  Future<List<LecturaCamino>> lecturasDelCamino(int nivel) => _lecturas('u.nivel = ?', nivel);

  /// Lo que escribiste en el párrafo de una unidad (va en el respaldo, con los
  /// ajustes).
  Future<String> parrafoEscrito(int unidad) async => await base.leerAjuste('parrafo_$unidad') ?? '';

  Future<void> guardarParrafo(int unidad, String texto) => base.guardarAjuste('parrafo_$unidad', texto.trim());

  /// Las palabras de las unidades [desde] a [hasta], en el orden del camino.
  Future<List<Palabra>> palabrasDeUnidades(int desde, int hasta) async {
    final filas = await _bd.rawQuery('''
      SELECT $columnasPalabra, ${Progreso.columnas}
      FROM c.unidad_palabras x
      JOIN c.palabras w ON w.id = x.palabra_id
      LEFT JOIN progreso_palabras p ON p.palabra = w.palabra
      WHERE x.unidad_id BETWEEN ? AND ? ORDER BY x.unidad_id, x.orden
    ''', [desde, hasta]);
    return filas.map(Palabra.desdeFila).toList();
  }

  /// Las oraciones de un nivel, sin las de sus textos (para el simulacro).
  Future<List<OracionCamino>> oracionesDelCamino(int nivel) async {
    final filas = await _bd.rawQuery(
        'SELECT o.* FROM c.oraciones o JOIN c.unidades u ON u.id = o.unidad_id '
        'WHERE u.nivel = ? AND o.lectura = 0 ORDER BY o.id',
        [nivel]);
    return filas.map(OracionCamino.desdeFila).toList();
  }

  /// Los caracteres que se escriben a mano hasta [nivel].
  Future<Set<String>> caracteresAMano(int nivel) async {
    final filas = await _bd.rawQuery('''
      SELECT k.caracter FROM c.unidad_caracteres x
      JOIN c.unidades u ON u.id = x.unidad_id
      JOIN c.caracteres k ON k.id = x.caracter_id
      WHERE u.nivel <= ?
    ''', [nivel]);
    return {for (final f in filas) f['caracter'] as String};
  }

  /// Oraciones para escribir con el teclado, al azar: de las unidades que ya
  /// empezaste o das por sabidas (si aún no hay, de la primera).
  Future<List<OracionCamino>> oracionesParaTeclear(int cuantas) async {
    final filas = await _bd.rawQuery('''
      SELECT o.* FROM c.oraciones o
      JOIN c.unidades u ON u.id = o.unidad_id
      LEFT JOIN progreso_unidades p ON p.unidad = u.id
      WHERE u.nivel < ? OR p.pasos > 0 OR u.id = (SELECT MIN(id) FROM c.unidades)
      ORDER BY RANDOM()
    ''', [await nivelDiario()]);
    final porTexto = <String, OracionCamino>{};
    for (final f in filas) {
      if (porTexto.length >= cuantas) break;
      final o = OracionCamino.desdeFila(f);
      if (seTeclea(o)) porTexto.putIfAbsent(o.chino, () => o);
    }
    return porTexto.values.toList();
  }

  // ═══════════════════════════════════════════════════════════════════════
  // Guiones para practicar con otra persona
  // ═══════════════════════════════════════════════════════════════════════

  static const _claveGuiones = 'guiones_practicados';

  /// Todos, o los de un [nivel].
  Future<List<Guion>> guiones([int? nivel]) async {
    final hechos = await _guionesPracticados();
    final frases = <(int, int), List<OracionCamino>>{};
    for (final f in await _bd.rawQuery('SELECT * FROM c.guion_frases ORDER BY guion_id, papel, orden')) {
      (frases[(f['guion_id'] as int, f['papel'] as int)] ??= []).add(OracionCamino.desdeFila(f));
    }
    final idioma = Idioma.ingles ? 'en' : 'es';
    return [
      for (final f in await _bd.rawQuery('SELECT * FROM c.guiones ORDER BY id'))
        if (nivel == null || f['nivel'] == nivel)
          Guion(
            id: f['id'] as int,
            nivel: f['nivel'] as int,
            caracter: f['caracter'] as String,
            titulo: f['titulo_$idioma'] as String,
            escena: f['escena_$idioma'] as String,
            practicado: hechos.contains(f['id']),
            papeles: [
              for (final (i, p) in (jsonDecode(f['papeles'] as String) as List).cast<Map<String, Object?>>().indexed)
                PapelGuion(
                  quien: p['quien_$idioma'] as String,
                  metas: (p['metas_$idioma'] as List).cast<String>(),
                  frases: frases[(f['id'] as int, i)] ?? const [],
                ),
            ],
          ),
    ];
  }

  Future<Set<int>> _guionesPracticados() async => {
        for (final x in (await base.leerAjuste(_claveGuiones) ?? '').split(',')) ?int.tryParse(x),
      };

  Future<void> marcarGuion(int id) async =>
      base.guardarAjuste(_claveGuiones, ({...await _guionesPracticados(), id}.toList()..sort()).join(','));

  // ═══════════════════════════════════════════════════════════════════════
  // Tu avance
  // ═══════════════════════════════════════════════════════════════════════

  /// Terminaste un paso (la prueba, solo si la aprobaste: abre la flor).
  Future<void> terminarPaso(int unidad, PasoUnidad paso, {DateTime? ahora}) async {
    final t = _segundos(ahora ?? DateTime.now());
    await _bd.transaction((txn) async {
      final fila = (await txn.query('progreso_unidades', where: 'unidad = ?', whereArgs: [unidad])).firstOrNull;
      final antes = fila?['pasos'] as int? ?? 0;
      final terminada = fila?['terminada'] as int? ?? 0;
      final abre = paso == PasoUnidad.prueba && terminada == 0;
      final conLectura = (await txn.rawQuery(
              'SELECT 1 FROM c.unidades WHERE id = ? AND lectura_es IS NOT NULL', [unidad]))
          .isNotEmpty;
      final demas = PasoUnidad.values
          .where((p) => p != PasoUnidad.prueba && (p != PasoUnidad.leer || conLectura));
      await txn.insert(
        'progreso_unidades',
        {
          'unidad': unidad,
          'pasos': antes | paso.bit,
          'terminada': abre ? t : terminada,
          'saltada': abre ? (demas.every((p) => antes & p.bit != 0) ? 0 : 1) : fila?['saltada'] as int? ?? 0,
          'ultima_vez': t,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (abre) await _repasarLoSabido(txn, unidad, ahora ?? DateTime.now());
    });
  }

  /// Aprobaste sin pasar por «Palabras»: las que no tenías entran a tus
  /// repasos como fáciles, para que no se pierdan de vista.
  Future<void> _repasarLoSabido(Transaction txn, int unidad, DateTime ahora) async {
    final faltan = await txn.rawQuery('''
      SELECT w.palabra FROM c.unidad_palabras x
      JOIN c.palabras w ON w.id = x.palabra_id
      LEFT JOIN progreso_palabras p ON p.palabra = w.palabra
      WHERE x.unidad_id = ? AND p.palabra IS NULL
    ''', [unidad]);
    for (final f in faltan) {
      await guardarRepaso(txn, TablaRepaso.palabras, f['palabra'] as String, Calificacion.facil, ahora);
    }
  }

  /// Anota una respuesta que no mueve ningún repaso (cuenta para tu meta).
  Future<void> anotarEnCamino(String elemento, {required bool correcto, int duracionMs = 0}) =>
      registrarEjercicio(tipoEjercicio, elemento, correcto: correcto, duracionMs: duracionMs);

  /// Las palabras de una unidad que ya practicas, para repasarlas juntas
  /// (primero las que más se te olvidan).
  Future<PlanDiario> repasoDeUnidad(int unidad) async {
    final filas = await _bd.rawQuery('''
      SELECT w.id FROM c.unidad_palabras x
      JOIN c.palabras w ON w.id = x.palabra_id
      JOIN progreso_palabras p ON p.palabra = w.palabra
      WHERE x.unidad_id = ? ORDER BY p.proximo_repaso
    ''', [unidad]);
    return PlanDiario(repasos: [for (final f in filas) Elemento(Habilidad.reconocer, f['id'] as int)], nuevos: const []);
  }
}
