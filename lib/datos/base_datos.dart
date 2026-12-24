// ─────────────────────────────────────────────────────────────────────────────
// base_datos.dart — Abre las dos bases de datos de la app
//
// La app usa DOS archivos SQLite:
//
//   contenido.db  Caracteres, radicales y ejemplos. Viene armado dentro de la
//                 app (assets/db/contenido.db). En el primer arranque, o
//                 cuando una actualización trae contenido nuevo, se copia a la
//                 carpeta de datos del teléfono. Nunca se modifica.
//
//   progreso.db   Tu avance (repaso espaciado), tu historial de repasos y
//                 tus ajustes. Se crea vacío y solo lo modifica la app. Como
//                 todo se guarda por CARÁCTER (no por número de fila), al
//                 actualizar el contenido no se pierde nada.
//
// Versiones del esquema de progreso.db:
//   1  progreso + ajustes
//   2  + historial (una fila por repaso: base de las estadísticas)
//   3  + lectura (capítulos de la sección «Leer» que ya terminaste)
//   4  + mis_libros, mis_capitulos, mis_parrafos (libros que agregaste tú)
//   5  + progreso_palabras (repaso espaciado del vocabulario) y ejercicios
//        (cada respuesta de tonos, escucha y pinyin: base de sus estadísticas)
//   6  + logros (los que desbloqueaste y cuándo) y protecciones (días que
//        cubrió el protector de racha)
//   7  + progreso_frases (repaso espaciado de las frases esenciales; por el
//        id fijo de cada frase, que no es un número de fila)
//   8  + estabilidad y dificultad en las tres tablas de repaso: el calendario
//        pasó de SM-2 a FSRS (ver srs.dart). Se calculan de tu historial al
//        abrir la app, con un respaldo antes (ver _pasarAFsrs)
//   9  + progreso_unidades (el camino: qué pasos hiciste de cada unidad y
//        cuándo la terminaste; por el número fijo de la unidad)
//
// Se abre una sola conexión a progreso.db y se "adjunta" contenido.db con el
// alias `c`. Así una misma consulta puede unir ambas:
//     SELECT … FROM c.caracteres LEFT JOIN progreso ON …
//
// Antes (v1) la app leía un JSON de 59 MB e insertaba 9,574 filas en el
// primer arranque. Ahora solo copia un archivo: el arranque es inmediato.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../plataforma/almacen.dart';
import '../plataforma/navegador.dart';
import 'registro_errores.dart';
import 'repaso.dart';
import 'respaldo.dart';
import 'version_contenido.dart';

/// Carga los bytes de la base de contenido empaquetada en la app.
/// En las pruebas se reemplaza para leer el archivo directamente del disco.
typedef CargadorContenido = Future<ByteData> Function();

Future<ByteData> _cargarDesdeAssets() async {
  // Versión web: la base viaja comprimida (43 MB → 15 MB; el flujo web.yml
  // deja el .gz junto al original). Si no está, se baja la normal.
  if (kIsWeb) {
    final bytes = await Navegador.descargarGzip('assets/assets/db/contenido.db.gz');
    if (bytes != null) return ByteData.sublistView(bytes);
  }
  return rootBundle.load('assets/db/contenido.db');
}

class BaseDatos {
  BaseDatos._(this.db, this.carpeta);

  /// Conexión principal (progreso.db con contenido.db adjunta como `c`).
  final Database db;

  /// Carpeta donde viven las bases (ahí también se guardan el respaldo
  /// previo a una importación y el registro de errores).
  final String carpeta;

  static const _archivoContenido = 'contenido.db';
  static const _archivoProgreso = 'progreso.db';
  static const _versionEsquemaProgreso = 9;

  /// Tu progreso tal como estaba antes de pasar a FSRS.
  static const archivoAntesFsrs = 'respaldo_antes_fsrs.${Respaldo.extension}';

  /// Abre (y si hace falta, prepara) las bases de datos.
  ///
  /// [carpeta] y [cargarContenido] solo se usan en las pruebas; en la app
  /// se toma la carpeta estándar de bases de datos del teléfono y el asset.
  static Future<BaseDatos> abrir({
    String? carpeta,
    CargadorContenido cargarContenido = _cargarDesdeAssets,
    String versionEsperada = kVersionContenido,
  }) async {
    final dir = carpeta ?? await getDatabasesPath();
    await Almacen.crearCarpeta(dir);

    // 1. Base de progreso (se crea la primera vez).
    final db = await openDatabase(
      p.join(dir, _archivoProgreso),
      version: _versionEsquemaProgreso,
      onCreate: _crearEsquemaProgreso,
      onUpgrade: _actualizarEsquemaProgreso,
    );

    // 2. ¿Hay que copiar (o reemplazar) la base de contenido?
    //
    // Ojo: sqflite reutiliza la conexión si sigue abierta de un arranque
    // anterior en el mismo proceso (en Android, al salir con "atrás" el
    // proceso puede seguir vivo; también pasa con el hot restart). En ese caso
    // `c` ya está adjunta y volver a adjuntarla daría "database c is already
    // in use", así que primero se revisa.
    final rutaContenido = p.join(dir, _archivoContenido);
    var adjunta = await _contenidoAdjunto(db);
    final versionLocal = await _leerAjuste(db, 'version_contenido');
    if (versionLocal != versionEsperada || !await Almacen.existe(rutaContenido)) {
      if (adjunta) {
        await db.execute('DETACH DATABASE c');
        adjunta = false;
      }
      await _copiarContenido(rutaContenido, cargarContenido);
      await _guardarAjuste(db, 'version_contenido', versionEsperada);
    }

    // 3. Adjuntar el contenido con el alias `c` (si no lo estaba ya).
    if (!adjunta) {
      await db.execute('ATTACH DATABASE ? AS c', [rutaContenido]);
    }
    await _pasarAFsrs(db, dir);
    return BaseDatos._(db, dir);
  }

  /// Quien viene de una versión con SM-2: guarda una copia de su progreso y
  /// calcula la memoria de FSRS de lo que ya practicó. Una sola vez; después
  /// no hay nada que completar.
  static Future<void> _pasarAFsrs(Database db, String dir) async {
    try {
      if (!await faltaMemoria(db)) return;
      final copia = p.join(dir, archivoAntesFsrs);
      if (!await Almacen.existe(copia)) await Almacen.escribir(copia, await Respaldo.exportar(db));
      await db.transaction(completarMemoria);
    } catch (e, pila) {
      // (Por ejemplo, sin espacio para la copia.) La app abre igual: cada
      // repaso deduce lo que falta (guardarRepaso) y esto se reintenta en el
      // siguiente arranque.
      await RegistroErrores.registrar('Paso a FSRS', e, pila);
    }
  }

  /// ¿La conexión ya tiene adjunta la base de contenido como `c`?
  static Future<bool> _contenidoAdjunto(Database db) async {
    final filas = await db.rawQuery('PRAGMA database_list');
    return filas.any((f) => f['name'] == 'c');
  }

  /// Escribe el archivo de contenido de forma segura: primero a un temporal
  /// y luego se renombra. Si la app se cierra a la mitad, no queda corrupto.
  static Future<void> _copiarContenido(String destino, CargadorContenido cargar) async {
    final datos = await cargar();
    await Almacen.escribir(destino, datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes));
  }

  /// Tablas de progreso.db (instalación nueva: ya con la última versión).
  static Future<void> _crearEsquemaProgreso(Database db, int version) async {
    // Una fila por carácter que hayas estudiado al menos una vez.
    await db.execute('''
      CREATE TABLE progreso (
        caracter          TEXT PRIMARY KEY,
        intervalo         INTEGER NOT NULL DEFAULT 0,   -- días entre repasos
        factor            REAL    NOT NULL DEFAULT 2.5, -- de SM-2; ya no cambia
        estabilidad       REAL,                         -- FSRS: días hasta 90 % de recuerdo
        dificultad        REAL,                         -- FSRS: 1 a 10
        aciertos_seguidos INTEGER NOT NULL DEFAULT 0,
        veces_visto       INTEGER NOT NULL DEFAULT 0,
        proximo_repaso    INTEGER NOT NULL DEFAULT 0,   -- segundos Unix
        primera_vez       INTEGER NOT NULL,             -- segundos Unix (límite diario)
        ultima_vez        INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_progreso_repaso ON progreso (proximo_repaso)');
    await db.execute('CREATE INDEX idx_progreso_primera ON progreso (primera_vez)');

    // Ajustes sencillos clave → valor (límite diario, versión del contenido…).
    await db.execute('''
      CREATE TABLE ajustes (
        clave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )
    ''');
    await _crearHistorial(db);
    await _crearLectura(db);
    await _crearMisLibros(db);
    await _crearPractica(db);
    await _crearHabito(db);
    await _crearFrases(db);
    await _crearCamino(db);
  }

  /// Quien ya tenía la app: se agregan las tablas nuevas sin tocar su avance.
  static Future<void> _actualizarEsquemaProgreso(Database db, int anterior, int nueva) async {
    if (anterior < 2) await _crearHistorial(db);
    if (anterior < 3) await _crearLectura(db);
    if (anterior < 4) await _crearMisLibros(db);
    if (anterior < 5) await _crearPractica(db);
    if (anterior < 6) await _crearHabito(db);
    if (anterior < 7) await _crearFrases(db);
    if (anterior < 8) {
      for (final t in TablaRepaso.values) {
        await _agregarColumna(db, t.tabla, 'estabilidad');
        await _agregarColumna(db, t.tabla, 'dificultad');
      }
    }
    if (anterior < 9) await _crearCamino(db);
  }

  /// El camino (ver camino.dart): una fila por unidad empezada.
  static Future<void> _crearCamino(Database db) => db.execute('''
      CREATE TABLE progreso_unidades (
        unidad     INTEGER PRIMARY KEY,          -- c.unidades.id
        pasos      INTEGER NOT NULL DEFAULT 0,   -- los terminados, un bit cada uno
        terminada  INTEGER NOT NULL DEFAULT 0,   -- segundos Unix; 0 = aún no
        saltada    INTEGER NOT NULL DEFAULT 0,   -- 1 = aprobaste su prueba sin cursarla
        ultima_vez INTEGER NOT NULL
      )
    ''');

  /// Agrega una columna REAL si la tabla no la tiene (las que se acaban de
  /// crear en esta misma actualización ya la traen).
  static Future<void> _agregarColumna(Database db, String tabla, String columna) async {
    final columnas = await db.rawQuery('PRAGMA table_info($tabla)');
    if (columnas.isEmpty || columnas.any((c) => c['name'] == columna)) return;
    await db.execute('ALTER TABLE $tabla ADD COLUMN $columna REAL');
  }

  /// Frases esenciales: repaso espaciado de cada frase, igual que el de las
  /// palabras. Se guarda con el id de la frase (c.frases.id), que es fijo.
  static Future<void> _crearFrases(Database db) async {
    await db.execute('''
      CREATE TABLE progreso_frases (
        frase             INTEGER PRIMARY KEY,          -- c.frases.id
        intervalo         INTEGER NOT NULL DEFAULT 0,
        factor            REAL    NOT NULL DEFAULT 2.5,
        estabilidad       REAL,
        dificultad        REAL,
        aciertos_seguidos INTEGER NOT NULL DEFAULT 0,
        veces_visto       INTEGER NOT NULL DEFAULT 0,
        proximo_repaso    INTEGER NOT NULL DEFAULT 0,   -- segundos Unix
        primera_vez       INTEGER NOT NULL,
        ultima_vez        INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_progreso_frases_repaso ON progreso_frases (proximo_repaso)');
  }

  /// Hábito (fase 6): logros desbloqueados y días cubiertos por el protector
  /// de racha ('2026-10-04', en la hora local del teléfono).
  static Future<void> _crearHabito(Database db) async {
    await db.execute('''
      CREATE TABLE logros (
        clave   TEXT PRIMARY KEY,   -- ver datos/logros.dart
        momento INTEGER NOT NULL    -- cuándo se desbloqueó (segundos Unix)
      )
    ''');
    await db.execute('''
      CREATE TABLE protecciones (
        dia     TEXT PRIMARY KEY,   -- día cubierto, 'AAAA-MM-DD'
        momento INTEGER NOT NULL    -- cuándo se aplicó
      )
    ''');
  }

  /// Práctica con audio (fase 5): repaso de palabras y ejercicios.
  /// Igual que el progreso de caracteres, todo se guarda por TEXTO (la palabra,
  /// la sílaba), no por número de fila.
  static Future<void> _crearPractica(Database db) async {
    await db.execute('''
      CREATE TABLE progreso_palabras (
        palabra           TEXT PRIMARY KEY,
        intervalo         INTEGER NOT NULL DEFAULT 0,
        factor            REAL    NOT NULL DEFAULT 2.5,
        estabilidad       REAL,
        dificultad        REAL,
        aciertos_seguidos INTEGER NOT NULL DEFAULT 0,
        veces_visto       INTEGER NOT NULL DEFAULT 0,
        proximo_repaso    INTEGER NOT NULL DEFAULT 0,   -- segundos Unix
        primera_vez       INTEGER NOT NULL,
        ultima_vez        INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_progreso_palabras_repaso ON progreso_palabras (proximo_repaso)');
    await db.execute('CREATE INDEX idx_progreso_palabras_primera ON progreso_palabras (primera_vez)');
    await db.execute('''
      CREATE TABLE ejercicios (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        tipo        TEXT    NOT NULL,             -- tono | tonos_palabra | escucha | pinyin | palabra
        elemento    TEXT    NOT NULL,             -- qué se preguntó: 'ma3', '图书馆'…
        momento     INTEGER NOT NULL,             -- segundos Unix
        resultado   INTEGER NOT NULL,             -- 1 acierto, 0 error (palabra y frase: 0, 3 o 5)
        respuesta   TEXT    NOT NULL DEFAULT '',  -- lo que contestaste ('2', 'ni3hao3'…)
        duracion_ms INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_ejercicios_momento ON ejercicios (momento)');
    await db.execute('CREATE INDEX idx_ejercicios_tipo ON ejercicios (tipo, momento)');
  }

  /// Libros que agregaste tú (TXT, EPUB o texto pegado). Solo viven en el
  /// teléfono y no van en el respaldo (tienes el archivo original).
  static Future<void> _crearMisLibros(Database db) async {
    await db.execute('''
      CREATE TABLE mis_libros (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        titulo     TEXT    NOT NULL,
        archivo    TEXT    NOT NULL,   -- nombre del archivo original ('' si fue texto pegado)
        formato    TEXT    NOT NULL,   -- txt | epub | texto
        nivel      INTEGER NOT NULL,   -- nivel HSK estimado (1-7; 0 = más difícil que 7-9)
        cobertura  REAL    NOT NULL,   -- fracción de caracteres conocidos en ese nivel
        caracteres INTEGER NOT NULL,   -- caracteres chinos en total
        agregado   INTEGER NOT NULL    -- segundos Unix
      )
    ''');
    await db.execute('''
      CREATE TABLE mis_capitulos (
        id       INTEGER PRIMARY KEY AUTOINCREMENT,
        libro_id INTEGER NOT NULL,
        orden    INTEGER NOT NULL,
        titulo   TEXT    NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE mis_parrafos (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        capitulo_id INTEGER NOT NULL,
        orden       INTEGER NOT NULL,
        chino       TEXT    NOT NULL,
        pinyin      TEXT    NOT NULL   -- JSON: una sílaba por carácter
      )
    ''');
    await db.execute('CREATE INDEX idx_mis_capitulos ON mis_capitulos (libro_id, orden)');
    await db.execute('CREATE INDEX idx_mis_parrafos ON mis_parrafos (capitulo_id, orden)');
  }

  /// Capítulos de «Leer» que terminaste. Se guardan con la CLAVE del libro
  /// (no su número de fila), igual que el progreso se guarda por carácter.
  static Future<void> _crearLectura(Database db) async {
    await db.execute('''
      CREATE TABLE lectura (
        libro    TEXT    NOT NULL,   -- clave del libro (c.libros.clave)
        capitulo INTEGER NOT NULL,   -- orden del capítulo (1, 2, 3…)
        momento  INTEGER NOT NULL,   -- cuándo lo terminaste (segundos Unix)
        PRIMARY KEY (libro, capitulo)
      )
    ''');
  }

  /// Una fila por cada vez que calificas un carácter.
  static Future<void> _crearHistorial(Database db) async {
    await db.execute('''
      CREATE TABLE historial (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        caracter     TEXT    NOT NULL,
        momento      INTEGER NOT NULL,             -- segundos Unix
        duracion_ms  INTEGER NOT NULL,             -- de que apareció la tarjeta a calificarla
        calificacion INTEGER NOT NULL,             -- 0 difícil, 3 medio, 5 fácil
        errores      INTEGER NOT NULL,             -- trazos fallados (incluye al revés)
        al_reves     INTEGER NOT NULL,             -- de esos, cuántos fueron al revés
        fallos       TEXT    NOT NULL DEFAULT '',  -- qué trazos: "0,3r,3" (r = al revés)
        modo_novato  INTEGER NOT NULL,             -- 1 con la silueta a la vista, 0 de memoria
        nuevo        INTEGER NOT NULL,             -- 1 si era la primera vez
        intervalo    INTEGER NOT NULL              -- días hasta el siguiente repaso
      )
    ''');
    await db.execute('CREATE INDEX idx_historial_momento ON historial (momento)');
    await db.execute('CREATE INDEX idx_historial_caracter ON historial (caracter)');
  }

  static Future<String?> _leerAjuste(Database db, String clave) async {
    final filas = await db.rawQuery('SELECT valor FROM ajustes WHERE clave = ?', [clave]);
    return filas.isEmpty ? null : filas.first['valor'] as String?;
  }

  static Future<void> _guardarAjuste(Database db, String clave, String valor) =>
      db.rawInsert('INSERT OR REPLACE INTO ajustes (clave, valor) VALUES (?, ?)', [clave, valor]);

  Future<String?> leerAjuste(String clave) => _leerAjuste(db, clave);

  Future<void> guardarAjuste(String clave, String valor) => _guardarAjuste(db, clave, valor);

  Future<void> cerrar() => db.close();
}
