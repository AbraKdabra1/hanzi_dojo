// ─────────────────────────────────────────────────────────────────────────────
// microfono.dart — Grabar tu voz para compararla con la nativa
//
// Lo grabado vive solo en la memoria mientras está abierta la pantalla: no se
// escribe en ningún archivo, no se guarda en la base y no sale del teléfono.
//
//   Android  → canal "hanzi_dojo/microfono" (Microfono.kt, AudioRecord)
//   iPhone   → el mismo canal (AppDelegate.swift, AVAudioEngine)
//   web      → el micrófono del navegador (MediaRecorder)
//
// El micrófono se abre al tocar el botón y se suelta al terminar; nunca queda
// abierto. La primera vez, el sistema pide permiso.
//
//   empezar()  → abre el micrófono (pide el permiso si falta)
//   nivel()    → qué tan fuerte se oye ahora, de 0 a 1
//   terminar() → lo que se grabó
//   cancelar() → lo tira
//   tocar()    → reproduce una grabación; termina cuando acaba de sonar
// ─────────────────────────────────────────────────────────────────────────────

import '../helpers/tono_voz.dart';
import 'microfono_canal.dart' if (dart.library.js_interop) 'microfono_web.dart' as sistema;

enum InicioGrabacion {
  /// Ya está grabando.
  grabando,

  /// No se dio permiso para usar el micrófono.
  sinPermiso,

  /// No hay micrófono, u otra app lo está usando.
  noDisponible,
}

abstract class Microfono {
  /// El del sistema; las pruebas ponen uno de mentira.
  static Microfono actual = sistema.crear();

  /// Lo más que dura una grabación: una frase larga.
  static const maximo = Duration(seconds: 12);

  Future<InicioGrabacion> empezar();
  Future<double> nivel();
  Future<VozGrabada?> terminar();
  Future<void> cancelar();
  Future<void> tocar(VozGrabada voz);
  Future<void> callar();

  /// Abre los ajustes de la app en el sistema, donde se da el permiso. false
  /// si no se puede (en la web).
  Future<bool> abrirAjustes();
}
