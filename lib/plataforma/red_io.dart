import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'descarga.dart';

class Red {
  Red._();

  /// GET de [url]; el cuerpo como texto, o null si no hay conexión, tarda
  /// más de [espera] o no responde 200.
  static Future<String?> obtenerTexto(Uri url, {Duration espera = const Duration(seconds: 12)}) async {
    final cliente = HttpClient()
      ..connectionTimeout = espera
      ..userAgent = 'Meizi-Hanzi';
    try {
      final pedido = await cliente.getUrl(url).timeout(espera);
      pedido.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final respuesta = await pedido.close().timeout(espera);
      if (respuesta.statusCode != 200) {
        await respuesta.drain<void>();
        return null;
      }
      return await respuesta.transform(utf8.decoder).join().timeout(espera);
    } on Object {
      return null;
    } finally {
      cliente.close(force: true);
    }
  }

  /// Baja [url] a [destino]. Si ahí ya hay una parte (se cortó la conexión),
  /// sigue desde donde se quedó. [tamano]: lo que debe medir el archivo.
  static Future<ResultadoDescarga> descargar(
    Uri url,
    String destino, {
    required int tamano,
    required ControlDescarga control,
    required void Function(int bajados) avance,
    Duration espera = const Duration(seconds: 30),
  }) async {
    final cliente = HttpClient()
      ..connectionTimeout = espera
      ..userAgent = 'Meizi-Hanzi';
    control.alCancelar = () => cliente.close(force: true);
    RandomAccessFile? salida;
    try {
      if (control.cancelada) return ResultadoDescarga.cancelada;
      final archivo = File(destino);
      var bajados = await archivo.exists() ? await archivo.length() : 0;
      if (bajados == tamano) return ResultadoDescarga.completa;
      if (bajados > tamano) bajados = 0;
      final pedido = await cliente.getUrl(url).timeout(espera);
      pedido.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (bajados > 0) pedido.headers.set(HttpHeaders.rangeHeader, 'bytes=$bajados-');
      final respuesta = await pedido.close().timeout(espera);
      if (respuesta.statusCode == HttpStatus.ok) {
        bajados = 0; // manda el archivo desde el principio
      } else if (respuesta.statusCode != HttpStatus.partialContent) {
        return ResultadoDescarga.sinConexion;
      }
      salida = await archivo.open(mode: bajados == 0 ? FileMode.write : FileMode.append);
      await for (final trozo in respuesta.timeout(espera)) {
        if (control.cancelada) return ResultadoDescarga.cancelada;
        await salida.writeFrom(trozo);
        bajados += trozo.length;
        avance(bajados);
      }
      return bajados == tamano ? ResultadoDescarga.completa : ResultadoDescarga.sinConexion;
    } on FileSystemException catch (e) {
      // 28: ENOSPC, no queda espacio.
      return e.osError?.errorCode == 28 ? ResultadoDescarga.sinEspacio : ResultadoDescarga.sinConexion;
    } on Object {
      return control.cancelada ? ResultadoDescarga.cancelada : ResultadoDescarga.sinConexion;
    } finally {
      control.alCancelar = null;
      await salida?.close();
      cliente.close(force: true);
    }
  }
}
