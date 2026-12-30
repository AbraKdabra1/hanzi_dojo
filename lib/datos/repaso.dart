// ─────────────────────────────────────────────────────────────────────────────
// repaso.dart — Guardar un repaso y pasar de SM-2 a FSRS
//
// Caracteres (escribir), palabras (reconocer) y frases se repasan igual y sus
// tablas tienen las mismas columnas; aquí está lo que comparten.
//
// Hasta la 2.2 el calendario era SM-2 (columnas `factor` e `intervalo`). FSRS
// necesita `estabilidad` y `dificultad`: completarMemoria las calcula para lo
// que aún no las tiene, repasando el historial en orden, repaso por repaso. Si
// de algo no está todo el historial, se deducen del factor y el intervalo. No
// cambia ninguna fecha: lo que tocaba mañana sigue tocando mañana, y FSRS
// decide a partir del siguiente repaso.
//
// Se llama al abrir la app tras actualizarla (con un respaldo antes, ver
// base_datos.dart) y al importar un respaldo viejo (respaldo.dart).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:sqflite/sqflite.dart';

import 'srs.dart';

/// Las tres tablas con repaso espaciado.
enum TablaRepaso {
  caracteres('progreso', 'caracter', "SELECT caracter AS clave, momento, calificacion AS q FROM historial"),
  palabras('progreso_palabras', 'palabra',
      "SELECT elemento AS clave, momento, resultado AS q FROM ejercicios WHERE tipo = 'palabra'"),
  frases('progreso_frases', 'frase',
      "SELECT CAST(elemento AS INTEGER) AS clave, momento, resultado AS q FROM ejercicios WHERE tipo = 'frase'");

  const TablaRepaso(this.tabla, this.columna, this._historial);

  final String tabla;

  /// La columna que identifica cada fila.
  final String columna;

  /// De dónde salen sus repasos pasados.
  final String _historial;

  /// Qué quería decir en SM-2 cada calificación, en los grados de FSRS.
  /// Al escribir (y en las frases) la app sugería "Fácil" con cero errores y
  /// "Medio" con uno o dos: para FSRS son "bien" y "con trabajo". En las
  /// palabras te calificabas tú y los nombres valen lo que dicen.
  int gradoAnterior(int q) => switch (q) {
        < 3 => 1,
        < 5 => this == palabras ? 3 : 2,
        _ => this == palabras ? 4 : 3,
      };
}

int _segundos(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
DateTime _fecha(int segundos) => DateTime.fromMillisecondsSinceEpoch(segundos * 1000);

/// Guarda cómo te fue con [clave] (su próximo repaso) y devuelve su nuevo
/// estado y si era la primera vez.
///
/// El estado anterior se lee de la base DENTRO de la transacción (no de la
/// tarjeta, que es una foto de cuando se cargó): si mientras tanto lo
/// practicaste en otra pantalla, no se pisa ese avance.
Future<({EstadoSrs estado, bool nuevo})> guardarRepaso(
  Transaction txn,
  TablaRepaso t,
  Object clave,
  Calificacion calificacion,
  DateTime ahora,
) async {
  final filas = await txn.rawQuery(
    'SELECT intervalo, factor, aciertos_seguidos, veces_visto, estabilidad, dificultad, ultima_vez FROM ${t.tabla} WHERE ${t.columna} = ?',
    [clave],
  );
  final f = filas.firstOrNull;
  final s = (f?['estabilidad'] as num?)?.toDouble();
  final d = (f?['dificultad'] as num?)?.toDouble();
  final estado = EstadoSrs(
    intervaloDias: f?['intervalo'] as int? ?? 0,
    aciertosSeguidos: f?['aciertos_seguidos'] as int? ?? 0,
    memoria: switch ((s, d)) {
      (final s?, final d?) => Memoria(s, d),
      // Practicado, pero aún sin pasar a FSRS (si completarMemoria no pudo).
      _ when f != null && (f['veces_visto'] as int) > 0 =>
        Fsrs.desdeSm2(intervaloDias: f['intervalo'] as int, factor: (f['factor'] as num).toDouble()),
      _ => null,
    },
    ultimaVez: f == null ? null : _fecha(f['ultima_vez'] as int),
  ).calificar(calificacion, ahora);

  final valores = [
    estado.intervaloDias,
    estado.aciertosSeguidos,
    estado.memoria!.estabilidad,
    estado.memoria!.dificultad,
    _segundos(estado.proximoRepaso(ahora)),
    _segundos(ahora),
  ];
  // Se actualiza la fila si existe; si no, se crea. (No se usa "UPSERT" porque
  // el SQLite de Android anterior a la versión 11 no lo soporta.)
  if (f != null) {
    await txn.rawUpdate('''
      UPDATE ${t.tabla} SET intervalo = ?, aciertos_seguidos = ?, estabilidad = ?, dificultad = ?,
             proximo_repaso = ?, ultima_vez = ?, veces_visto = veces_visto + 1
      WHERE ${t.columna} = ?
    ''', [...valores, clave]);
  } else {
    await txn.rawInsert('''
      INSERT INTO ${t.tabla} (intervalo, aciertos_seguidos, estabilidad, dificultad, proximo_repaso,
                              ultima_vez, primera_vez, veces_visto, ${t.columna})
      VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?)
    ''', [...valores, _segundos(ahora), clave]);
  }
  return (estado: estado, nuevo: f == null);
}

/// ¿Hay algo ya practicado que aún no tenga su memoria de FSRS?
Future<bool> faltaMemoria(DatabaseExecutor db) async {
  for (final t in TablaRepaso.values) {
    final filas =
        await db.rawQuery('SELECT 1 FROM ${t.tabla} WHERE estabilidad IS NULL AND veces_visto > 0 LIMIT 1');
    if (filas.isNotEmpty) return true;
  }
  return false;
}

/// Calcula la memoria de FSRS de todo lo que no la tiene. Devuelve cuántas
/// filas completó. Se puede llamar las veces que sea: solo toca lo que falta.
Future<int> completarMemoria(Transaction txn) async {
  var completadas = 0;
  for (final t in TablaRepaso.values) {
    final faltan = await txn.rawQuery(
        'SELECT ${t.columna} AS clave, intervalo, factor, veces_visto FROM ${t.tabla} '
        'WHERE estabilidad IS NULL AND veces_visto > 0');
    if (faltan.isEmpty) continue;

    final repasos = <Object, List<(DateTime, int)>>{};
    for (final h in await txn.rawQuery('SELECT * FROM (${t._historial}) ORDER BY momento')) {
      (repasos[h['clave']!] ??= []).add((_fecha(h['momento'] as int), h['q'] as int));
    }

    final lote = txn.batch();
    for (final f in faltan) {
      final suyos = repasos[f['clave']!] ?? const [];
      final m = suyos.isNotEmpty && suyos.length >= (f['veces_visto'] as int)
          ? memoriaDeHistorial([for (final (cuando, q) in suyos) (cuando, t.gradoAnterior(q))])
          : Fsrs.desdeSm2(intervaloDias: f['intervalo'] as int, factor: (f['factor'] as num).toDouble());
      lote.rawUpdate('UPDATE ${t.tabla} SET estabilidad = ?, dificultad = ? WHERE ${t.columna} = ?',
          [m.estabilidad, m.dificultad, f['clave']]);
      completadas++;
    }
    await lote.commit(noResult: true);
  }
  return completadas;
}

/// La memoria que queda después de una serie de repasos (cuándo, grado), en
/// orden. [repasos] no puede estar vacío.
Memoria memoriaDeHistorial(List<(DateTime, int)> repasos) {
  var (antes, grado) = repasos.first;
  var m = Fsrs.primera(grado);
  for (final (cuando, g) in repasos.skip(1)) {
    final dias = diasEntre(antes, cuando);
    m = Fsrs.siguiente(m, g, dias < 0 ? 0 : dias);
    antes = cuando;
  }
  return m;
}
