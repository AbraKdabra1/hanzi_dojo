// ─────────────────────────────────────────────────────────────────────────────
// sesion_diaria.dart — «Continuar»: una sola cola con todo lo que toca hoy
//
// La app junta los repasos vencidos de las tres cosas que se repasan y algo
// nuevo de cada una, y decide el orden. No hay nada que elegir.
//   · escribir   → caracteres, a mano. Nuevos, solo los de la lista oficial de
//                  escritura (1,200); los demás se aprenden a RECONOCER dentro
//                  de las palabras que los usan. Los que ya escribías por tu
//                  cuenta se siguen repasando.
//   · reconocer  → palabras: cómo se leen y qué significan.
//   · frases     → oír y elegir, o armar la frase.
//
// Cómo se arma (PlanDiario, ver repositorio_diario.dart):
//   1. Lo nuevo de cada día sale de tu meta diaria (Ritmo). Con demasiados
//      repasos atrasados no entra nada nuevo hasta ponerte al corriente.
//   2. Repasos y nuevos se reparten de forma pareja (intercalar): ni todo lo
//      difícil junto ni veinte tarjetas iguales seguidas.
//   3. Va por rondas de [SesionDiaria.tarjetasPorRonda]: al terminar una se
//      puede parar o seguir, y no se pierde nada.
//
// Durante la ronda: lo nuevo primero se enseña y unas tarjetas después se
// pregunta; lo "Difícil" vuelve tras unas tarjetas.
//
// Todo esto es cálculo puro, para poder probarlo.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'srs.dart';

/// Qué se practica en una tarjeta.
enum Habilidad {
  escribir(segundos: 25),
  reconocer(segundos: 9),
  frase(segundos: 16);

  const Habilidad({required this.segundos});

  /// Lo que tarda una tarjeta, más o menos (para «unos 8 min»).
  final int segundos;
}

/// Un carácter, una palabra o una frase de la cola: solo su id; el contenido
/// lo carga la pantalla.
class Elemento {
  const Elemento(this.habilidad, this.id);

  final Habilidad habilidad;
  final int id;

  @override
  bool operator ==(Object other) => other is Elemento && other.habilidad == habilidad && other.id == id;

  @override
  int get hashCode => Object.hash(habilidad, id);

  @override
  String toString() => '${habilidad.name}:$id';
}

/// Una tarjeta de la cola: [conocer] enseña algo nuevo, sin preguntar.
class Tarjeta {
  const Tarjeta(this.elemento, {this.conocer = false, this.recienVisto = false});

  final Elemento elemento;
  final bool conocer;

  /// Se acaba de enseñar en esta sesión.
  final bool recienVisto;

  @override
  String toString() => '${conocer ? '+' : ''}$elemento';
}

/// Cuánto entra de nuevo cada día según tu meta diaria.
class Ritmo {
  const Ritmo({required this.palabras, required this.caracteres, required this.frases});

  final int palabras;
  final int caracteres;
  final int frases;

  int get total => palabras + caracteres + frases;

  /// La mitad de la meta es para lo nuevo (la otra mitad son los repasos que
  /// eso genera): 6 de cada 10, palabras; 3, caracteres; 1, frases.
  factory Ritmo.deMeta(int meta) {
    final total = math.max(2, meta ~/ 2);
    final frases = total ~/ 8;
    final caracteres = math.max(1, (total * 0.3).round());
    return Ritmo(palabras: total - frases - caracteres, caracteres: caracteres, frases: frases);
  }

  /// Con más repasos vencidos que esto no entra nada nuevo.
  static int topeRepasos(int meta) => math.max(60, meta * 3);
}

/// Lo que toca hoy, ya decidido.
class PlanDiario {
  const PlanDiario({required this.repasos, required this.nuevos});

  static const vacio = PlanDiario(repasos: [], nuevos: []);

  /// Repasos vencidos, el más atrasado primero.
  final List<Elemento> repasos;
  final List<Elemento> nuevos;

  bool get alDia => repasos.isEmpty && nuevos.isEmpty;

  /// Minutos que llevará todo (los nuevos salen dos veces), al menos 1.
  int get minutos {
    var s = 0;
    for (final e in repasos) {
      s += e.habilidad.segundos;
    }
    for (final e in nuevos) {
      s += e.habilidad.segundos * 2;
    }
    return alDia ? 0 : math.max(1, (s / 60).round());
  }
}

/// Mezcla varias listas de forma pareja, sin cambiar el orden dentro de cada
/// una: de 6 y 2 salen a a a b a a a b.
List<T> intercalar<T>(List<List<T>> listas) {
  final con = <(double, int, T)>[
    for (final (k, lista) in listas.indexed)
      for (final (i, x) in lista.indexed) ((i + 1) / (lista.length + 1), k, x),
  ]..sort((a, b) {
      final d = a.$1.compareTo(b.$1);
      return d != 0 ? d : a.$2 - b.$2;
    });
  return [for (final (_, _, x) in con) x];
}

class SesionDiaria {
  SesionDiaria(PlanDiario plan) : _cola = _primeraRonda(plan);

  /// Tarjetas de una ronda (un poco más si hay errores que repetir).
  static const tarjetasPorRonda = 30;

  /// Tarjetas que deben pasar antes de volver a ver algo.
  static const separacion = 3;

  final List<Tarjeta> _cola;
  int _hechas = 0;

  /// Cuántas contestaste bien o mal en esta ronda, por habilidad.
  final Map<Habilidad, int> contestadas = {for (final h in Habilidad.values) h: 0};
  int nuevos = 0;
  int repasados = 0;

  static List<Tarjeta> _primeraRonda(PlanDiario plan) {
    List<List<Elemento>> porHabilidad(List<Elemento> lista) => [
          for (final h in Habilidad.values) [for (final e in lista) if (e.habilidad == h) e],
        ];
    final nuevos = plan.nuevos.toSet();
    final todo = intercalar([...porHabilidad(plan.repasos), ...porHabilidad(plan.nuevos)]);
    final cola = <Tarjeta>[];
    var largo = 0;
    for (final e in todo) {
      final conocer = nuevos.contains(e);
      largo += conocer ? 2 : 1;
      if (largo > tarjetasPorRonda) break;
      cola.add(Tarjeta(e, conocer: conocer));
    }
    return cola;
  }

  /// La tarjeta que toca (null: terminó la ronda).
  Tarjeta? get actual => _cola.firstOrNull;

  /// Cuánto llevas de la ronda, de 0 a 1. Lo nuevo cuenta por dos: enseñarlo y
  /// preguntarlo.
  double get avance {
    final faltan = _cola.length + _cola.where((t) => t.conocer).length;
    return _hechas + faltan == 0 ? 1 : _hechas / (_hechas + faltan);
  }

  void _volverA(Tarjeta t) => _cola.insert(math.min(separacion, _cola.length), t);

  /// Ya viste algo nuevo ([Tarjeta.conocer]): en unas tarjetas se pregunta.
  void conocido() {
    final t = _cola.removeAt(0);
    _hechas++;
    _volverA(Tarjeta(t.elemento, recienVisto: true));
  }

  /// Contestaste la tarjeta actual. [eraNuevo]: es tu primera respuesta.
  void contestada(Calificacion c, {required bool eraNuevo}) {
    final t = _cola.removeAt(0);
    _hechas++;
    contestadas[t.elemento.habilidad] = contestadas[t.elemento.habilidad]! + 1;
    eraNuevo ? nuevos++ : repasados++;
    if (!c.aprobado) _volverA(Tarjeta(t.elemento));
  }

  /// La tarjeta actual ya no se puede mostrar (dejó de existir en el
  /// contenido): se salta.
  void saltar() => _cola.removeAt(0);
}
