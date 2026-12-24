import 'descarga.dart';

class Red {
  Red._();

  /// En la web no se usa (la versión web se actualiza sola).
  static Future<String?> obtenerTexto(Uri url, {Duration espera = const Duration(seconds: 12)}) async => null;

  static Future<ResultadoDescarga> descargar(
    Uri url,
    String destino, {
    required int tamano,
    required ControlDescarga control,
    required void Function(int bajados) avance,
    Duration espera = const Duration(seconds: 30),
  }) async =>
      ResultadoDescarga.sinConexion;
}
