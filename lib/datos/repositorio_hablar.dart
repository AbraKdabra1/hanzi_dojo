// ─────────────────────────────────────────────────────────────────────────────
// repositorio_hablar.dart — Consultas de «Tu tono» y «Sonidos parecidos»
//
// Tu voz nunca pasa por aquí: de cada intento solo se guarda si salió el tono
// y a cuál se pareció (tabla ejercicios).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:typed_data';

import '../helpers/juez_tono.dart';
import '../helpers/tono_voz.dart';
import '../idioma.dart';
import 'pares.dart';
import 'practica.dart';
import 'repositorio.dart';
import 'repositorio_practica.dart';

/// Una palabra para decir, con la curva de su grabación nativa.
class PalabraParaDecir {
  const PalabraParaDecir(this.palabra, this.nativa);

  final Palabra palabra;
  final CurvaTono nativa;
}

extension HablarRepositorio on Repositorio {
  /// Palabras hasta [nivel] de [silabas] sílabas (1 o 2) para practicar el
  /// tono: con grabación, con curva y que la app sepa juzgar.
  Future<List<PalabraParaDecir>> palabrasParaDecir({
    required int nivel,
    required int silabas,
    int cantidad = 10,
  }) async {
    final filas = await base.db.rawQuery(
      'SELECT $columnasPalabra, v.puntos FROM c.curvas v JOIN c.palabras w ON w.id = v.palabra_id '
      'WHERE w.nivel_hsk BETWEEN 1 AND ? AND length(w.palabra) = ? ORDER BY random() LIMIT ?',
      [nivel, silabas, cantidad * 2],
    );
    return [
      for (final f in filas)
        if (Palabra.desdeFila(f) case final p when JuezTono.puede(p.tonos))
          PalabraParaDecir(p, CurvaTono.desdeBytes(f['puntos'] as Uint8List)),
    ].take(cantidad).toList();
  }

  /// Las parejas de sílabas de [contraste], con caracteres comunes.
  Future<List<ParSonidos>> paresDe(Contraste contraste, Set<String> grabadas) async {
    final filas = await base.db.rawQuery(
      "SELECT caracter, pinyin_num, pinyin, coalesce(significado_es, significado_en) AS es, significado_en AS en "
      "FROM c.caracteres WHERE nivel_hsk > 0 AND pinyin_num != '' ORDER BY nivel_hsk, frecuencia DESC",
    );
    return contraste.pares([
      for (final f in filas)
        (
          f['caracter'] as String,
          f['pinyin_num'] as String,
          f['pinyin'] as String,
          (Idioma.ingles ? f['en'] : f['es']) as String? ?? '',
        ),
    ], grabadas);
  }

  /// El contraste en el que más fallas (con al menos 5 respuestas), o null.
  Future<Contraste?> contrasteDificil() async {
    final filas = await base.db.rawQuery(
      'SELECT elemento, count(*) AS n, sum(resultado >= 1) AS bien FROM ejercicios WHERE tipo = ? GROUP BY elemento',
      [TipoEjercicio.pares],
    );
    (Contraste, double)? peor;
    for (final c in Contraste.values) {
      var n = 0, bien = 0;
      for (final f in filas) {
        if (!(f['elemento'] as String).startsWith('${c.name}:')) continue;
        n += f['n'] as int;
        bien += f['bien'] as int;
      }
      if (n < 5 || bien == n) continue;
      if (peor == null || bien / n < peor.$2) peor = (c, bien / n);
    }
    return peor?.$1;
  }
}
