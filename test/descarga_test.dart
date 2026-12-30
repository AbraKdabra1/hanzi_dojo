// La descarga de la versión nueva, contra un servidor de verdad en esta
// computadora: completa, cortada a la mitad, cancelada y con errores.
//   flutter test test/descarga_test.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/plataforma/red.dart';

void main() {
  final apk = Uint8List.fromList([for (var i = 0; i < 300000; i++) (i * 7 + i ~/ 251) % 256]);
  late HttpServer servidor;
  late Directory carpeta;
  late String destino;
  late Uri url;

  /// Los rangos que se pidieron (null = el archivo entero).
  late List<String?> rangos;

  /// Qué hace el servidor con cada pedido.
  late Future<void> Function(HttpRequest pedido) atender;

  Future<void> mandar(HttpRequest pedido, {bool conRango = true}) async {
    final r = RegExp(r'bytes=(\d+)-').firstMatch(pedido.headers.value('range') ?? '');
    final desde = r == null || !conRango ? 0 : int.parse(r.group(1)!);
    pedido.response
      ..statusCode = desde > 0 ? 206 : 200
      ..contentLength = apk.length - desde
      ..add(Uint8List.sublistView(apk, desde));
    await pedido.response.close();
  }

  /// Manda solo los primeros [n] bytes y corta la conexión.
  Future<void> cortar(HttpRequest pedido, int n) async {
    pedido.response.contentLength = apk.length;
    final s = await pedido.response.detachSocket();
    s.add(Uint8List.sublistView(apk, 0, n));
    await s.flush();
    s.destroy();
  }

  Future<ResultadoDescarga> bajar({ControlDescarga? control, void Function(int)? avance, Duration? espera}) =>
      Red.descargar(
        url,
        destino,
        tamano: apk.length,
        control: control ?? ControlDescarga(),
        avance: avance ?? (_) {},
        espera: espera ?? const Duration(seconds: 5),
      );

  setUp(() async {
    carpeta = await Directory.systemTemp.createTemp('meizi_descarga');
    destino = '${carpeta.path}/app.apk.parte';
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    url = Uri.parse('http://127.0.0.1:${servidor.port}/app.apk');
    rangos = [];
    atender = mandar;
    servidor.listen((p) {
      if (p.uri.path == '/app.apk') rangos.add(p.headers.value('range'));
      atender(p).catchError((Object _) {});
    });
  });

  tearDown(() async {
    await servidor.close(force: true);
    await carpeta.delete(recursive: true);
  });

  test('completa, con su avance', () async {
    final avances = <int>[];
    expect(await bajar(avance: avances.add), ResultadoDescarga.completa);
    expect(await File(destino).readAsBytes(), apk);
    expect(avances.last, apk.length);
    expect(avances, [...avances]..sort());
  });

  test('cortada a la mitad: sigue desde donde se quedó', () async {
    atender = (p) => cortar(p, 100000);
    expect(await bajar(), ResultadoDescarga.sinConexion);
    final hay = await File(destino).length();
    expect(hay, inInclusiveRange(1, 100000));
    atender = mandar;
    expect(await bajar(), ResultadoDescarga.completa);
    expect(rangos, [null, 'bytes=$hay-']);
    expect(await File(destino).readAsBytes(), apk);
  });

  test('sigue también si el servidor manda a otra dirección, como GitHub', () async {
    await File(destino).writeAsBytes(apk.sublist(0, 5000));
    atender = (p) async {
      if (p.uri.path == '/otra.apk') {
        expect(p.headers.value('range'), 'bytes=5000-');
        return mandar(p);
      }
      await p.response.redirect(url.replace(path: '/otra.apk'));
    };
    expect(await bajar(), ResultadoDescarga.completa);
    expect(await File(destino).readAsBytes(), apk);
  });

  test('si el servidor no sabe seguir, empieza de nuevo', () async {
    await File(destino).writeAsBytes(apk.sublist(0, 5000));
    atender = (p) => mandar(p, conRango: false);
    expect(await bajar(), ResultadoDescarga.completa);
    expect(await File(destino).readAsBytes(), apk);
  });

  test('ya estaba completa: no se pide otra vez', () async {
    await File(destino).writeAsBytes(apk);
    expect(await bajar(), ResultadoDescarga.completa);
    expect(rangos, isEmpty);
  });

  test('cancelada mientras espera a la red: responde al momento', () async {
    final control = ControlDescarga();
    atender = (p) async {
      p.response.contentLength = apk.length;
      p.response.add(Uint8List.sublistView(apk, 0, 50000));
      await p.response.flush(); // y se queda callado
    };
    final reloj = Stopwatch()..start();
    final r = bajar(control: control, espera: const Duration(seconds: 20), avance: (_) {
      Future<void>.delayed(const Duration(milliseconds: 100), control.cancelar);
    });
    expect(await r, ResultadoDescarga.cancelada);
    expect(reloj.elapsed, lessThan(const Duration(seconds: 10)));
    await File(destino).delete(); // ya soltó el archivo
  });

  test('servidor callado o con error: sin conexión', () async {
    atender = (p) async {};
    expect(await bajar(espera: const Duration(milliseconds: 300)), ResultadoDescarga.sinConexion);
    atender = (p) async {
      p.response.statusCode = 404;
      await p.response.close();
    };
    expect(await bajar(), ResultadoDescarga.sinConexion);
    expect(await File(destino).exists(), isFalse);
  });
}
