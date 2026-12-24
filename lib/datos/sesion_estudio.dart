// ─────────────────────────────────────────────────────────────────────────────
// sesion_estudio.dart — Decide qué carácter sigue al escribir por nivel
//
// Las reglas (lo difícil vuelve, lo nuevo se enseña y luego se pregunta, el
// límite diario) son las de sesion_repaso.dart. Aquí, además, la práctica
// libre de un solo carácter: se muestra una vez y termina.
//
// La lógica no depende de la base de datos: recibe una FuenteSesion. En la
// app es el Repositorio; en las pruebas, una versión falsa en memoria.
// ─────────────────────────────────────────────────────────────────────────────

import 'modelos.dart';
import 'repositorio.dart';
import 'sesion_repaso.dart';
import 'srs.dart';

export 'sesion_repaso.dart' show FinSesion;

/// Lo que la sesión necesita de la base de datos.
abstract class FuenteSesion {
  Future<Caracter?> siguiente(FiltroEstudio filtro,
      {required bool permitirNuevos, required Set<int> excluir});
  Future<Caracter?> caracter(int id);
  Future<void> registrarRespuesta(Caracter c, Calificacion calificacion,
      {DetallePractica detalle = const DetallePractica()});
  Future<int> nuevosHoy();
  Future<int> limiteNuevosPorDia();
  Future<bool> quedanNuevos(FiltroEstudio filtro);
}

/// El Repositorio real cumple con FuenteSesion.
class FuenteRepositorio implements FuenteSesion {
  FuenteRepositorio(this.repo);
  final Repositorio repo;

  @override
  Future<Caracter?> siguiente(FiltroEstudio filtro,
          {required bool permitirNuevos, required Set<int> excluir}) =>
      repo.siguiente(filtro, permitirNuevos: permitirNuevos, excluir: excluir);
  @override
  Future<Caracter?> caracter(int id) => repo.caracter(id);
  @override
  Future<void> registrarRespuesta(Caracter c, Calificacion calificacion,
          {DetallePractica detalle = const DetallePractica()}) =>
      repo.registrarRespuesta(c, calificacion, detalle: detalle);
  @override
  Future<int> nuevosHoy() => repo.nuevosHoy();
  @override
  Future<int> limiteNuevosPorDia() => repo.limiteNuevosPorDia();
  @override
  Future<bool> quedanNuevos(FiltroEstudio filtro) => repo.quedanNuevos(filtro);
}

class SesionEstudio extends SesionRepaso<Caracter> {
  SesionEstudio(this.fuente, this.filtro);

  final FuenteSesion fuente;
  final FiltroEstudio filtro;

  DetallePractica _detalle = const DetallePractica();

  @override
  int idDe(Caracter c) => c.id;
  @override
  bool esNuevo(Caracter c) => c.progreso == null;
  @override
  Future<Caracter?> buscar(int id) => fuente.caracter(id);
  @override
  Future<Caracter?> pedir({required bool permitirNuevos, required Set<int> excluir}) =>
      fuente.siguiente(filtro, permitirNuevos: permitirNuevos, excluir: excluir);
  @override
  Future<void> guardar(Caracter c, Calificacion calificacion) =>
      fuente.registrarRespuesta(c, calificacion, detalle: _detalle);
  @override
  Future<int> nuevosHoy() => fuente.nuevosHoy();
  @override
  Future<int> limiteNuevos() => fuente.limiteNuevosPorDia();
  @override
  Future<bool> quedanNuevos() => fuente.quedanNuevos(filtro);

  @override
  Future<Caracter?> siguiente() async {
    if (!filtro.esUnico) return super.siguiente();
    if (mostradas > 0) {
      fin = FinSesion.unicoTerminado;
      return null;
    }
    final c = await fuente.siguiente(filtro, permitirNuevos: true, excluir: const {});
    if (c == null) fin = FinSesion.unicoTerminado;
    return c;
  }

  /// Registra la calificación del carácter que acabas de practicar
  /// (y, en el historial, cómo te fue: [detalle]).
  Future<void> responder(Caracter c, Calificacion calificacion,
      {DetallePractica detalle = const DetallePractica()}) {
    _detalle = detalle;
    return calificar(c, calificacion, puedeVolver: !filtro.esUnico);
  }
}

/// ¿Se ve la silueta al escribir? Las primeras veces sí; en cuanto lo escribes
/// bien una vez, de memoria. Si vuelves a fallar, regresa. Recién enseñado
/// ([recienVisto]) se intenta sin ella.
bool conSiluetaPara(Progreso? progreso, {bool recienVisto = false}) =>
    !recienVisto && (progreso == null || progreso.aciertosSeguidos == 0);
