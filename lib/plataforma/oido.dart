// ─────────────────────────────────────────────────────────────────────────────
// oido.dart — Reconocer lo que dices, en el propio teléfono
//
// Dos modelos de k2-fsa/sherpa-onnx (assets/oido/, licencia Apache 2.0) oyen la
// grabación que ya está en la memoria: uno escribe los sonidos con su tono y el
// otro, los caracteres. Nada sale del teléfono ni se guarda. Qué significa lo
// que oyeron lo decide helpers/oido.dart.
//
//   Android y iPhone → plataforma/oido_sherpa.dart
//   web              → no hay (habría que bajar 50 MB): se compara de oído
//
//   preparar() → los deja listos (la primera vez, un par de segundos)
//   escuchar() → lo que se oyó; null si no se pudo
// ─────────────────────────────────────────────────────────────────────────────

import '../helpers/oido.dart';
import '../helpers/tono_voz.dart';
import 'oido_nada.dart' if (dart.library.io) 'oido_sherpa.dart' as sistema;

abstract class Oido {
  /// El del sistema; las pruebas ponen uno de mentira.
  static Oido actual = sistema.crear();

  /// Ajustes › «Reconocer lo que dices».
  static bool activo = true;

  /// ¿Se puede en este aparato, y está encendido?
  static bool get disponible => activo && actual.sePuede;

  bool get sePuede;
  Future<void> preparar();
  Future<LoOido?> escuchar(VozGrabada voz);
}
