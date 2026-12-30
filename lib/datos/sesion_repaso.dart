// ─────────────────────────────────────────────────────────────────────────────
// sesion_repaso.dart — Lo que comparten las sesiones de un solo tema
//
// Escribir caracteres (sesion_estudio.dart) y repasar palabras (practica.dart)
// siguen las mismas reglas:
//   1. Lo que calificaste "Difícil" vuelve a salir en esta misma sesión,
//      después de [tarjetasAntesDeVolver] tarjetas.
//   2. Algo nuevo sale dos veces: primero se enseña ([conocer]) y unas
//      tarjetas después se pregunta. Solo la pregunta se califica y cuenta.
//   3. Luego van los repasos vencidos y después lo nuevo, hasta el límite
//      diario (Ajustes). Al llegar al límite, la sesión termina con la opción
//      de "estudiar más".
//
// La sesión de todos los días, que mezcla los tres temas, es
// sesion_diaria.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'srs.dart';

/// Por qué terminó la sesión.
enum FinSesion {
  /// No queda nada: ni repasos vencidos ni nuevos.
  completo,

  /// Llegaste al límite de nuevos por hoy (pero quedan nuevos).
  limiteDiario,

  /// Modo de un solo carácter: ya se practicó.
  unicoTerminado,
}

abstract class SesionRepaso<T extends Object> {
  /// Tarjetas que deben pasar antes de volver a ver algo.
  static const tarjetasAntesDeVolver = 3;

  /// Si es true, se ignora el límite diario de nuevos (botón "Estudiar más").
  bool ignorarLimite = false;

  int _mostradas = 0;
  int _nuevos = 0;
  int _repasados = 0;

  /// Lo que vuelve a salir: id → número de tarjeta a partir del cual sale.
  final Map<int, int> _vuelven = {};

  /// De [_vuelven], lo que ya se enseñó y falta preguntar.
  final Set<int> _porPreguntar = {};

  /// Cómo terminó la sesión (null mientras siga).
  FinSesion? fin;

  /// La tarjeta actual se enseña (true) o se pregunta (false).
  bool conocer = false;

  /// Los que empezaste y los que repasaste en esta sesión.
  int get nuevos => _nuevos;
  int get repasados => _repasados;
  int get mostradas => _mostradas;

  // ── Lo que pone cada tema ────────────────────────────────────────────────

  int idDe(T cosa);
  bool esNuevo(T cosa);
  Future<T?> buscar(int id);

  /// El siguiente repaso vencido o, si [permitirNuevos], uno nuevo.
  Future<T?> pedir({required bool permitirNuevos, required Set<int> excluir});
  Future<void> guardar(T cosa, Calificacion calificacion);
  Future<int> nuevosHoy();
  Future<int> limiteNuevos();
  Future<bool> quedanNuevos();

  // ── La sesión ────────────────────────────────────────────────────────────

  Future<T?> _volver(int id) {
    _vuelven.remove(id);
    _porPreguntar.remove(id);
    conocer = false;
    return buscar(id);
  }

  /// Devuelve lo siguiente, o null si la sesión terminó (ver [fin]).
  Future<T?> siguiente() async {
    // 1. ¿Algo ya esperó lo suficiente para volver?
    final listo = _vuelven.entries.where((e) => e.value <= _mostradas).map((e) => e.key).firstOrNull;
    if (listo != null) return _volver(listo);

    // 2. Repasos vencidos y, si se puede, nuevos.
    final permitirNuevos =
        ignorarLimite || await nuevosHoy() + _porPreguntar.length < await limiteNuevos();
    final cosa = await pedir(permitirNuevos: permitirNuevos, excluir: _vuelven.keys.toSet());
    if (cosa != null) {
      conocer = esNuevo(cosa);
      return cosa;
    }

    // 3. No hay nada más: lo que falta por volver sale ya.
    if (_vuelven.isNotEmpty) return _volver(_vuelven.keys.first);

    fin = !permitirNuevos && await quedanNuevos() ? FinSesion.limiteDiario : FinSesion.completo;
    return null;
  }

  /// Ya viste lo nuevo ([conocer]): en unas tarjetas se pregunta.
  void conocido(T cosa) {
    _mostradas++;
    final id = idDe(cosa);
    _porPreguntar.add(id);
    _vuelven[id] = _mostradas + tarjetasAntesDeVolver;
  }

  /// Guarda la calificación de lo que acabas de contestar.
  Future<void> calificar(T cosa, Calificacion calificacion, {bool puedeVolver = true}) async {
    if (esNuevo(cosa)) {
      _nuevos++;
    } else {
      _repasados++;
    }
    await guardar(cosa, calificacion);
    _mostradas++;
    if (!calificacion.aprobado && puedeVolver) _vuelven[idDe(cosa)] = _mostradas + tarjetasAntesDeVolver;
  }

  /// Continúa después de llegar al límite diario.
  void estudiarMas() {
    ignorarLimite = true;
    fin = null;
  }
}
