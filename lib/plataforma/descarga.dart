// ─────────────────────────────────────────────────────────────────────────────
// descarga.dart — Cómo termina una descarga y cómo se cancela
//
// Lo comparten red_io.dart (teléfono) y red_web.dart (la web no descarga nada).
// ─────────────────────────────────────────────────────────────────────────────

enum ResultadoDescarga { completa, cancelada, sinConexion, sinEspacio }

/// Para cancelar una descarga en curso, aunque esté esperando a la red.
class ControlDescarga {
  bool _cancelada = false;

  bool get cancelada => _cancelada;

  /// Lo pone quien descarga: corta la conexión.
  void Function()? alCancelar;

  void cancelar() {
    _cancelada = true;
    alCancelar?.call();
  }
}
