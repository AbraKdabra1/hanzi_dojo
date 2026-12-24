// ─────────────────────────────────────────────────────────────────────────────
// repositorio_camino.dart — Consultas del camino
//
// Se agregan al Repositorio como extensión. Tablas:
//   c.unidades, c.unidad_palabras, c.unidad_caracteres, c.gramatica y
//   c.oraciones  → el contenido (solo lectura; ver herramientas_datos/camino.py)
//   progreso_unidades → qué pasos hiciste y cuáles terminaste
// Las palabras y los caracteres que se aprenden aquí van a las tablas de
// repaso de siempre: no hay dos calendarios.
// ─────────────────────────────────────────────────────────────────────────────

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
    List<OracionCamino> de(int? punto) =>
        [for (final o in oraciones) if (o['gramatica_id'] == punto) OracionCamino.desdeFila(o)];
    final caracteres = await _bd
        .rawQuery('SELECT caracter_id AS id FROM c.unidad_caracteres WHERE unidad_id = ? ORDER BY orden', [unidad]);
    return ContenidoUnidad(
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
    );
  }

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

  /// Todas las oraciones de los niveles hasta [nivel] (para el simulacro).
  Future<List<OracionCamino>> oracionesDelCamino(int nivel) async {
    final filas = await _bd.rawQuery(
        'SELECT o.* FROM c.oraciones o JOIN c.unidades u ON u.id = o.unidad_id WHERE u.nivel = ? ORDER BY o.id',
        [nivel]);
    return filas.map(OracionCamino.desdeFila).toList();
  }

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
      final demas = PasoUnidad.values.where((p) => p != PasoUnidad.prueba);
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
