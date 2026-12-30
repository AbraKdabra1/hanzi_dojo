// Grabarte y compararte con la voz nativa: lo que suena y lo que se graba es
// siempre de la línea que se ve.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/helpers/tono_voz.dart';
import 'package:hanzi_dojo/plataforma/microfono.dart';
import 'package:hanzi_dojo/plataforma/microfono_canal.dart' as canal;
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/comparador.dart';
import 'package:hanzi_dojo/widgets/tarjeta_dialogo.dart';

import 'ayudas.dart';

OracionCamino _linea(int id, String chino) => OracionCamino(
    id: id, chino: chino, pinyin: 'x', silabas: const ['x1', 'x1'], palabras: const [], espanol: 'x', ingles: 'x');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MicrofonoDeMentira mic;
  setUp(() {
    Voz.desactivada = true;
    mic = MicrofonoDeMentira(() => voz(tonoDe(1)));
    Microfono.actual = mic;
  });

  Future<void> abrir(WidgetTester t, {List<OracionCamino>? dichas}) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TarjetaDecir(
          dialogo: [_linea(1, '你好'), _linea(2, '谢谢'), _linea(3, '再见')],
          papel: null,
          onDicha: (l) => dichas?.add(l),
          onSiguiente: () {},
        ),
      ),
    ));
    await t.pump();
  }

  Future<void> toca(WidgetTester t, Finder que) async {
    await t.tap(que);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  /// El grabador mide el silencio con el reloj de verdad.
  Future<void> pasan(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('comparar sin esperar a que el micrófono se cierre solo', (t) async {
    final dichas = <OracionCamino>[];
    await abrir(t, dichas: dichas);
    mic.hablando = true;
    await toca(t, find.byIcon(Icons.mic_rounded));
    await pasan(t, 300);
    await toca(t, find.text('Ya la dije: comparar'));
    expect(mic.abierto, 0, reason: 'con el botón también se termina de grabar');
    expect(mic.tocadas, 1, reason: 'y lo grabado sirve para comparar');
    expect(find.text('La tuya'), findsOneWidget);
    await toca(t, find.text('Sí, seguir'));
    expect(find.text('谢谢'), findsOneWidget);
    mic.hablando = false;
    final antes = mic.tocadas;
    await pasan(t, 2000);
    expect(mic.tocadas, antes, reason: 'la grabación de la primera no suena en la segunda');
    expect(find.text('Ya la dije: comparar'), findsOneWidget, reason: 'la segunda no se ha dicho');
    expect(dichas.map((l) => l.id), [1]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('al seguir se calla lo que estaba sonando', (t) async {
    mic.dura = const Duration(minutes: 1); // en una computadora ocupada, 3 s se acaban antes de mirar
    await abrir(t);
    await toca(t, find.byIcon(Icons.mic_rounded));
    await pasan(t, 2500);
    expect(mic.sonando, isNotNull, reason: 'la tuya suena en cuanto terminas');
    await toca(t, find.text('La tuya'));
    expect(mic.sonando, isNull, reason: 'el mismo botón la calla');
    await toca(t, find.text('La tuya'));
    expect(mic.sonando, isNotNull);
    await toca(t, find.text('Sí, seguir'));
    expect(mic.sonando, isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('si no se oyó nada, la línea no cuenta como dicha', (t) async {
    final dichas = <OracionCamino>[];
    mic.siguiente = () => VozGrabada(Int16List(16000), 16000);
    await abrir(t, dichas: dichas);
    await toca(t, find.byIcon(Icons.mic_rounded));
    await pasan(t, 1800);
    expect(find.textContaining('No te oí'), findsOneWidget);
    expect(find.text('Sí, seguir'), findsNothing);
    expect(dichas, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('dos toques seguidos en «Sí, seguir» no se saltan una línea', (t) async {
    await abrir(t);
    await toca(t, find.text('Ya la dije: comparar'));
    await t.tap(find.text('Sí, seguir'));
    await t.tap(find.text('Sí, seguir'));
    await t.pump();
    expect(find.text('谢谢'), findsOneWidget);
    expect(find.text('再见'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sin haberte grabado, el panel ofrece grabarte y no cuenta dos veces', (t) async {
    final dichas = <OracionCamino>[];
    await abrir(t, dichas: dichas);
    await toca(t, find.text('Ya la dije: comparar'));
    expect(find.text('La tuya'), findsNothing);
    await toca(t, find.text('Grabar la mía'));
    await pasan(t, 1800);
    expect(find.text('La tuya'), findsOneWidget);
    expect(find.text('Oír las dos voces'), findsOneWidget);
    expect(dichas, hasLength(1));
    await toca(t, find.text('Otra vez'));
    expect(find.text('La tuya'), findsNothing);
    expect(find.text('Ya la dije: comparar'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  group('el comparador', () {
    late List<String> paso;
    late Completer<void> nativa;
    late Comparador c;

    setUp(() {
      paso = [];
      nativa = Completer<void>();
      mic.dura = const Duration(seconds: 1);
      c = Comparador(
        nativa: ({bool lento = false}) {
          paso.add(lento ? 'nativa lenta' : 'nativa');
          return (nativa = Completer<void>()).future;
        },
        alGrabar: () => paso.add('grabada'),
      );
    });

    testWidgets('las dos voces suenan una tras otra, y se pueden callar', (t) async {
      await c.grabador.tocar();
      await c.grabador.terminar();
      expect(paso, ['grabada']);
      unawaited(c.oir(const [QueSuena.nativa, QueSuena.tuya]));
      await t.pump();
      expect((c.suena, mic.tocadas), (QueSuena.nativa, 0));
      nativa.complete();
      await t.pump();
      expect((c.suena, mic.tocadas), (QueSuena.tuya, 1));
      await t.pump(const Duration(seconds: 2));
      expect(c.suena, isNull);

      unawaited(c.oir(const [QueSuena.nativa, QueSuena.tuya], lento: true));
      await t.pump();
      unawaited(c.callar());
      nativa.complete();
      await t.pump(const Duration(seconds: 2));
      expect((paso.last, c.suena, mic.tocadas), ('nativa lenta', null, 1), reason: 'la tuya ya no suena');
      c.dispose();
    });

    testWidgets('al grabar se calla lo que suena, y al oír se deja de grabar', (t) async {
      unawaited(c.oir(const [QueSuena.nativa]));
      await t.pump();
      unawaited(c.grabador.tocar());
      await t.pump();
      expect((c.suena, c.grabador.grabando), (null, true));
      unawaited(c.oir(const [QueSuena.nativa]));
      await t.pump();
      expect((c.suena, c.grabador.grabando, mic.abierto), (QueSuena.nativa, false, 0));
      expect(paso, ['nativa', 'nativa'], reason: 'lo que se estaba grabando se tiró');
      c.dispose();
    });

    testWidgets('pasar a otra cosa mientras se entrega la grabación', (t) async {
      await c.grabador.tocar();
      final fin = c.grabador.terminar();
      await c.nueva();
      await fin;
      expect(paso, isEmpty);
      expect(c.voz, isNull);
      c.dispose();
    });
  });

  testWidgets('callar alcanza a la grabación que apenas iba a empezar', (t) async {
    const nombre = MethodChannel('hanzi_dojo/microfono');
    final llamadas = <String>[];
    final empieza = Completer<void>();
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(nombre, (l) async {
      llamadas.add(l.method);
      if (l.method == 'tocar') await empieza.future;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(nombre, null));
    final real = canal.crear();
    var termino = false;
    unawaited(real.tocar(voz(tonoDe(1))).then((_) => termino = true));
    await t.pump();
    unawaited(real.callar());
    empieza.complete();
    await t.pump();
    await t.pump();
    expect(llamadas, ['tocar', 'callar']);
    expect(termino, isTrue);
  });
}
