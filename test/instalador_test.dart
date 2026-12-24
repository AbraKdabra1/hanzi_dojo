// Actualizar desde la app: los pasos (bajar, comprobar, instalar), qué dice el
// aviso en cada uno y qué pasa si algo falla. La descarga de verdad se prueba
// en descarga_test.dart; aquí Android y la red son de mentira.
//   flutter test test/instalador_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/helpers/actualizaciones.dart';
import 'package:hanzi_dojo/helpers/instalador.dart';
import 'package:hanzi_dojo/plataforma/red.dart';
import 'package:hanzi_dojo/tema.dart';
import 'package:hanzi_dojo/widgets/aviso_version.dart';

const _mb = 1024 * 1024;

VersionNueva _nueva([String version = '4.0.0-beta.3']) => VersionNueva(
      version: version,
      pagina: Uri.parse('https://github.com/AbraKdabra1/hanzi_dojo/releases/tag/v$version'),
      descarga: Uri.parse('https://github.com/descarga/$version/arm64.apk'),
      tamano: 65 * _mb,
      sha256: 'a' * 64,
    );

void main() {
  final enlace = TestWidgetsFlutterBinding.ensureInitialized();
  final instalador = Instalador.unico;

  // El Android de mentira.
  late List<String> pedidos;
  late Set<String> listos; // los APK ya comprobados en la caché
  late bool permiso;
  late bool oficial;
  late bool loDa; // ¿se activa el permiso en la pantalla de Android?

  // La red de mentira: qué contesta cada intento.
  late List<Future<ResultadoDescarga> Function(void Function(int) avance, ControlDescarga control)> red;

  setUp(() {
    pedidos = [];
    listos = {};
    permiso = true;
    oficial = true;
    loDa = true;
    red = [];
    instalador.reiniciar();
    Instalador.pausa = Duration.zero;
    Instalador.descargar = (url, destino,
        {required tamano, required control, required avance, espera = const Duration(seconds: 30)}) {
      pedidos.add('bajar');
      expect(destino, endsWith('.apk.parte'));
      return red.isEmpty ? Future.value(ResultadoDescarga.completa) : red.removeAt(0)(avance, control);
    };
    enlace.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/instalar'), (llamada) async {
      final archivo = (llamada.arguments as Map?)?['archivo'] as String?;
      if (llamada.method != 'preparar') pedidos.add(llamada.method);
      switch (llamada.method) {
        case 'preparar':
          return {'ruta': '/cache/actualizacion/$archivo.parte', 'lista': listos.contains(archivo)};
        case 'comprobar':
          expect((llamada.arguments as Map)['sha256'], 'a' * 64);
          if (oficial) listos.add(archivo!);
          return oficial;
        case 'instalar':
          return !listos.contains(archivo) ? 'noEsta' : (permiso ? 'abierto' : 'sinPermiso');
        case 'permiso':
          return permiso = loDa;
        case 'borrar':
          listos.clear();
          return true;
      }
      return null;
    });
  });

  tearDown(() =>
      enlace.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/instalar'), null));

  test('baja, comprueba y queda lista', () async {
    final fases = <FaseInstalador>[];
    void anotar() {
      if (fases.isEmpty || fases.last != instalador.fase) fases.add(instalador.fase);
    }

    instalador.addListener(anotar);
    await instalador.bajar(_nueva());
    instalador.removeListener(anotar);
    expect(fases, [FaseInstalador.bajando, FaseInstalador.comprobando, FaseInstalador.lista]);
    expect(pedidos, ['bajar', 'comprobar']);
    expect(await instalador.instalar(_nueva()), ResultadoInstalar.abierto);
  });

  test('si se corta, insiste mientras avance; sin avanzar, se rinde a la tercera', () async {
    Future<ResultadoDescarga> Function(void Function(int), ControlDescarga) corta(int hasta) => (avance, _) async {
          avance(hasta);
          return ResultadoDescarga.sinConexion;
        };
    red = [for (var i = 1; i <= 6; i++) corta(i * 10 * _mb)];
    await instalador.bajar(_nueva());
    expect(instalador.fase, FaseInstalador.lista);
    expect(pedidos.where((p) => p == 'bajar').length, 7);

    listos.clear();
    pedidos.clear();
    red = [for (var i = 0; i < 9; i++) (_, _) async => ResultadoDescarga.sinConexion];
    await instalador.bajar(_nueva());
    expect(instalador.falla, FallaInstalador.conexion);
    expect(pedidos, ['bajar', 'bajar', 'bajar']);
  });

  test('un archivo que no es el oficial no se puede instalar', () async {
    oficial = false;
    await instalador.bajar(_nueva());
    expect(instalador.fase, FaseInstalador.falla);
    expect(instalador.falla, FallaInstalador.archivo);
    expect(await instalador.instalar(_nueva()), ResultadoInstalar.falla);
  });

  test('sin espacio: no insiste', () async {
    red = [(_, _) async => ResultadoDescarga.sinEspacio];
    await instalador.bajar(_nueva());
    expect(instalador.falla, FallaInstalador.espacio);
    expect(pedidos, ['bajar']);
  });

  test('cancelar y volver a empezar espera a que la primera suelte el archivo', () async {
    final primera = Completer<ResultadoDescarga>();
    red = [(_, _) => primera.future];
    final una = instalador.bajar(_nueva());
    await pumpEventQueue();
    instalador.cancelar();
    expect(instalador.fase, FaseInstalador.espera);
    final otra = instalador.bajar(_nueva());
    await pumpEventQueue();
    expect(pedidos, ['bajar']);
    primera.complete(ResultadoDescarga.cancelada);
    await una;
    await otra;
    expect(pedidos, ['bajar', 'bajar', 'comprobar']);
    expect(instalador.fase, FaseInstalador.lista);
  });

  test('una versión más nueva empieza de cero', () async {
    await instalador.bajar(_nueva());
    await instalador.revisar(_nueva('4.0.0-beta.4'));
    expect(instalador.fase, FaseInstalador.espera);
  });

  group('el aviso', () {
    var descartada = false;

    Future<void> mostrar(WidgetTester tester, [VersionNueva? nueva]) async {
      descartada = false;
      await tester.pumpWidget(MaterialApp(
        theme: temaHanziDojo(),
        home: Scaffold(
          body: ListView(
            children: [TarjetaVersionNueva(nueva: nueva ?? _nueva(), onDescartar: () => descartada = true)],
          ),
        ),
      ));
      await tester.pump();
    }

    testWidgets('«Actualizar» muestra el avance y abre el instalador', (tester) async {
      final fin = Completer<ResultadoDescarga>();
      late void Function(int) avanzar;
      red = [
        (avance, _) {
          avanzar = avance;
          return fin.future;
        }
      ];
      await mostrar(tester);
      expect(find.textContaining('Son 65 MB'), findsOneWidget);
      await tester.tap(find.text('Actualizar'));
      await tester.pump();
      avanzar(23 * _mb);
      await tester.pump();
      expect(find.text('Bajando: 23 de 65 MB'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(23 / 65, 0.01));
      expect(find.text('Actualizar'), findsNothing);
      expect(find.text('Ahora no'), findsNothing);
      fin.complete(ResultadoDescarga.completa);
      await tester.pump();
      await tester.pump();
      expect(pedidos, ['bajar', 'comprobar', 'instalar']);
      // Si no confirma en Android, el botón sigue ahí.
      await tester.pump();
      expect(find.text('Instalar'), findsOneWidget);
    });

    testWidgets('la primera vez explica el permiso y después instala', (tester) async {
      permiso = false;
      await mostrar(tester);
      await tester.tap(find.text('Actualizar'));
      await tester.pumpAndSettle();
      expect(find.text('Falta un permiso'), findsOneWidget);
      expect(pedidos, ['bajar', 'comprobar', 'instalar']);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(pedidos, ['bajar', 'comprobar', 'instalar', 'permiso', 'instalar']);
    });

    testWidgets('sin dar el permiso queda el navegador, y se puede reintentar', (tester) async {
      permiso = loDa = false;
      await mostrar(tester);
      await tester.tap(find.text('Actualizar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Android no dejó'), findsOneWidget);
      expect(find.text('Con el navegador'), findsOneWidget);
      loDa = true;
      pedidos.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(pedidos, ['instalar', 'permiso', 'instalar']); // no se baja otra vez
    });

    testWidgets('si ya estaba bajada, ofrece instalar', (tester) async {
      listos.add('Meizi_Hanzi_4.0.0-beta.3.apk');
      await mostrar(tester);
      await tester.pump();
      await tester.tap(find.text('Instalar'));
      await tester.pump();
      expect(pedidos, ['instalar']);
    });

    testWidgets('cancelar', (tester) async {
      red = [(_, control) => Completer<ResultadoDescarga>().future];
      await mostrar(tester);
      await tester.tap(find.text('Actualizar'));
      await tester.pump();
      await tester.tap(find.text('Cancelar'));
      await tester.pump();
      expect(find.text('Actualizar'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('si falla, se puede reintentar o usar el navegador', (tester) async {
      oficial = false;
      await mostrar(tester);
      await tester.tap(find.text('Actualizar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('no era el oficial'), findsOneWidget);
      expect(find.text('Con el navegador'), findsOneWidget);
      oficial = true;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(pedidos.last, 'instalar');
    });

    testWidgets('«Ahora no» borra lo bajado', (tester) async {
      listos.add('Meizi_Hanzi_4.0.0-beta.3.apk');
      await mostrar(tester);
      await tester.tap(find.text('Ahora no'));
      await tester.pump();
      expect(descartada, isTrue);
      expect(listos, isEmpty);
    });

    testWidgets('sin huella que comprobar (o en iPhone), el navegador de siempre', (tester) async {
      final pagina = _nueva().pagina;
      await mostrar(tester, VersionNueva(version: '4.0.0-beta.3', pagina: pagina, descarga: pagina));
      expect(find.text('Descargar'), findsOneWidget);
      expect(find.text('Actualizar'), findsNothing);
      expect(pedidos, isEmpty);
    });

    testWidgets('cabe con la letra al doble en un teléfono angosto', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      red = [(_, _) async => ResultadoDescarga.sinEspacio];
      await mostrar(tester);
      await tester.tap(find.text('Actualizar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Libera unos 195 MB'), findsOneWidget);
    });
  });
}
