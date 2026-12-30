// ─────────────────────────────────────────────────────────────────────────────
// red.dart — Internet (solo el aviso de versión nueva y su descarga)
//
// En el teléfono se usa el HttpClient de Dart (red_io.dart). En la web no hace
// falta: la versión web se actualiza sola al abrirla (red_web.dart no hace
// nada).
// ─────────────────────────────────────────────────────────────────────────────

export 'descarga.dart';
export 'red_io.dart' if (dart.library.js_interop) 'red_web.dart';
