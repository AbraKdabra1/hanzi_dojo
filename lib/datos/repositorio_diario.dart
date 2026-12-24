// ─────────────────────────────────────────────────────────────────────────────
// repositorio_diario.dart — Qué toca hoy (el plan de «Continuar»)
//
// Se agrega al Repositorio como extensión. Las reglas están explicadas en
// sesion_diaria.dart; aquí se leen de la base los repasos vencidos y se
// escoge qué entra de nuevo.
//
// Mientras te queden unidades del camino, lo nuevo sale de ahí y el plan solo
// trae repasos. Si tu nivel está más adelante (o ya las terminaste), lo nuevo
// sale de la lista de tu nivel, como siempre.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import 'practica.dart';
import 'repositorio.dart';
import 'repositorio_camino.dart';
import 'repositorio_frases.dart';
import 'repositorio_habito.dart';
import 'repositorio_practica.dart';
import 'sesion_diaria.dart';

int _segundos(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

extension DiarioRepositorio on Repositorio {
  Database get _bd => base.db;

  /// Lo que toca hoy. Con [deMas] (ya cumpliste y quieres seguir) entra otra
  /// tanda de nuevos aunque ya hayas empezado los del día.
  Future<PlanDiario> planDelDia({DateTime? ahora, bool deMas = false}) async {
    final t = ahora ?? DateTime.now();
    final meta = await metaDiaria();
    final repasos = await _vencidos(t);
    if (repasos.length > Ritmo.topeRepasos(meta) || await unidadActual(ahora: t) != null) {
      return PlanDiario(repasos: repasos, nuevos: const []);
    }

    final ritmo = Ritmo.deMeta(meta);
    // Los topes de Ajustes solo cuentan si los pusiste tú.
    Future<int> cuota(int delRitmo, String ajuste, Future<int> hoy) async {
      if (deMas) return delRitmo;
      final tope = int.tryParse(await base.leerAjuste(ajuste) ?? '') ?? delRitmo;
      return math.max(0, math.min(delRitmo, tope) - await hoy);
    }

    final frasesHoy = _contar('SELECT count(*) AS n FROM progreso_frases WHERE primera_vez >= ?',
        [_segundos(DateTime(t.year, t.month, t.day))]);
    final palabras =
        await _palabrasNuevas(await cuota(ritmo.palabras, 'palabras_por_dia', nuevasPalabrasHoy(ahora: t)));
    final caracteres = await _caracteresNuevos(
        await cuota(ritmo.caracteres, 'nuevos_por_dia', nuevosHoy(ahora: t)), palabras.map((p) => p.$2));
    final frases = await _frasesNuevas(await cuota(ritmo.frases, 'frases_por_dia', frasesHoy));
    return PlanDiario(repasos: repasos, nuevos: [
      for (final (id, _) in palabras) Elemento(Habilidad.reconocer, id),
      for (final id in caracteres) Elemento(Habilidad.escribir, id),
      for (final id in frases) Elemento(Habilidad.frase, id),
    ]);
  }

  /// De qué nivel HSK es lo nuevo de cada día (1-7). Lo pone el examen de
  /// ubicación y se puede cambiar en Ajustes; mientras tanto, el nivel en el
  /// que practicabas.
  Future<int> nivelDiario() async {
    final guardado = int.tryParse(await base.leerAjuste('nivel_diario') ?? '');
    if (guardado != null) return guardado.clamp(1, 7);
    final nivel = await ultimaUbicacion() ?? await nivelPractica();
    await guardarNivelDiario(nivel);
    return nivel;
  }

  Future<void> guardarNivelDiario(int nivel) => base.guardarAjuste('nivel_diario', '$nivel');

  Future<int> _contar(String sql, List<Object?> args) async =>
      (await _bd.rawQuery(sql, args)).first['n'] as int? ?? 0;

  /// Repasos vencidos de las tres tablas, el más atrasado primero. Solo lo que
  /// sigue existiendo en el contenido.
  Future<List<Elemento>> _vencidos(DateTime t) async {
    final filas = await _bd.rawQuery('''
      SELECT 0 AS h, x.id AS id, p.proximo_repaso AS cuando
      FROM progreso p JOIN c.caracteres x ON x.caracter = p.caracter WHERE p.proximo_repaso <= ?
      UNION ALL
      SELECT 1, w.id, p.proximo_repaso
      FROM progreso_palabras p JOIN c.palabras w ON w.palabra = p.palabra WHERE p.proximo_repaso <= ?
      UNION ALL
      SELECT 2, f.id, p.proximo_repaso
      FROM progreso_frases p JOIN c.frases f ON f.id = p.frase WHERE p.proximo_repaso <= ?
      ORDER BY cuando, h, id
    ''', List.filled(3, _segundos(t)));
    return [for (final f in filas) Elemento(Habilidad.values[f['h'] as int], f['id'] as int)];
  }

  /// Los caracteres que ya conoces, por escribirlos o por las palabras que
  /// los usan.
  Future<Set<String>> _conocidos() async => {
        for (final f in await _bd.rawQuery('SELECT caracter FROM progreso')) f['caracter'] as String,
        for (final f in await _bd.rawQuery('SELECT palabra FROM progreso_palabras'))
          for (final r in (f['palabra'] as String).runes) String.fromCharCode(r),
      };

  /// Palabras nuevas (id, texto): de tu nivel y, cuando se acaban, del
  /// siguiente. Primero las hechas de caracteres que ya conoces.
  Future<List<(int, String)>> _palabrasNuevas(int cuantas) async {
    if (cuantas <= 0) return const [];
    final filas = await _bd.rawQuery('''
      SELECT w.id, w.palabra, w.nivel_hsk FROM c.palabras w
      LEFT JOIN progreso_palabras p ON p.palabra = w.palabra
      WHERE p.palabra IS NULL AND w.nivel_hsk >= ? ORDER BY w.nivel_hsk, w.orden
    ''', [await nivelDiario()]);
    final conocidos = await _conocidos();
    final elegidas = <(int, String)>[];
    final quedan = [for (final f in filas) (f['nivel_hsk'] as int, f['id'] as int, f['palabra'] as String)];
    while (elegidas.length < cuantas && quedan.isNotEmpty) {
      final nivel = quedan.first.$1;
      final id = elegirPalabraNueva(
          [for (final (_, id, texto) in quedan.takeWhile((q) => q.$1 == nivel)) (id, texto)], conocidos);
      final i = quedan.indexWhere((q) => q.$2 == id);
      if (i < 0) break;
      final (_, elegida, texto) = quedan.removeAt(i);
      elegidas.add((elegida, texto));
      conocidos.addAll([for (final r in texto.runes) String.fromCharCode(r)]);
    }
    return elegidas;
  }

  /// Caracteres nuevos para escribir a mano, de la lista oficial de escritura:
  /// primero los de las palabras que ya conoces (y las que entran hoy,
  /// [conPalabras]), que así se refuerzan; luego, los de tu nivel.
  Future<List<int>> _caracteresNuevos(int cuantos, Iterable<String> conPalabras) async {
    if (cuantos <= 0) return const [];
    final nivel = await nivelDiario();
    final conocidos = {
      ...await _conocidos(),
      for (final p in conPalabras)
        for (final r in p.runes) String.fromCharCode(r),
    };
    final filas = await _bd.rawQuery('''
      SELECT x.id, x.caracter, x.nivel_hsk FROM c.caracteres x
      LEFT JOIN progreso p ON p.caracter = x.caracter
      WHERE x.nivel_escritura IS NOT NULL AND p.caracter IS NULL
      ORDER BY x.nivel_escritura, x.nivel_hsk, x.frecuencia DESC, x.orden_oficial
    ''');
    bool conocido(Map<String, Object?> f) => conocidos.contains(f['caracter']);
    bool delNivel(Map<String, Object?> f) => (f['nivel_hsk'] as int) >= nivel;
    return [
      for (final f in [
        ...filas.where(conocido),
        ...filas.where((f) => !conocido(f) && delNivel(f)),
        ...filas.where((f) => !conocido(f) && !delNivel(f)),
      ].take(cuantos))
        f['id'] as int,
    ];
  }

  /// Frases nuevas, en el orden de la app (saludos, cortesía…).
  Future<List<int>> _frasesNuevas(int cuantas) async {
    if (cuantas <= 0) return const [];
    final todas = await frasesSinPracticar();
    return [for (final f in todas.take(cuantas)) f.id];
  }
}
