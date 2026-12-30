// Lo que se ve al grabarte: qué se entendió (widgets/panel_oido.dart), siempre
// de la línea que se ve, y nada si está apagado o no se puede.
//   flutter test test/panel_oido_test.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/helpers/oido.dart';
import 'package:hanzi_dojo/plataforma/microfono.dart';
import 'package:hanzi_dojo/plataforma/oido.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/tarjeta_dialogo.dart';

import 'ayudas.dart';

OracionCamino _linea(int id, String chino, List<String> silabas) => OracionCamino(
    id: id, chino: chino, pinyin: silabas.join(' '), silabas: silabas, palabras: const [], espanol: 'x', ingles: 'x');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Fuera de las pruebas de pantalla, para que la lista sirva en todas.
  setUpAll(Voz.lecturas);

  late MicrofonoDeMentira mic;
  late OidoDeMentira oido;
  setUp(() {
    Voz.desactivada = true;
    mic = MicrofonoDeMentira(() => voz(tonoDe(1)));
    Microfono.actual = mic;
    oido = OidoDeMentira(const LoOido(sonidos: ['nǐ', 'hǎo'], escrito: '你好'));
    Oido.actual = oido;
    Oido.activo = true;
  });

  Future<void> abrir(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TarjetaDecir(
          dialogo: [
            _linea(1, '你好！', const ['nǐ', 'hǎo', '']),
            _linea(2, '是谁？', const ['shì', 'shéi', '']),
          ],
          papel: null,
          onDicha: (_) {},
          onSiguiente: () {},
        ),
      ),
    ));
    await t.pump();
  }

  /// Espera a que [listo], mirando la pantalla de verdad cada 50 ms.
  Future<void> esperar(WidgetTester t, bool Function() listo) async {
    for (var i = 0; i < 400 && !listo(); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(listo(), isTrue);
  }

  Finder texto(String s) => find.text(s);

  Future<void> grabar(WidgetTester t) async {
    final antes = oido.escuchadas;
    await t.tap(find.byTooltip('Grabar tu voz'));
    await esperar(t, () => oido.escuchadas > antes || (!Oido.disponible && mic.tocadas > 0));
  }

  testWidgets('se entendió todo', (t) async {
    await abrir(t);
    await grabar(t);
    await esperar(t, () => texto('Se entendió todo').evaluate().isNotEmpty);
    expect(oido.preparado, 1, reason: 'los modelos se abren al tocar el micrófono');
    // Al pasar a la siguiente, eso se borra.
    await t.tap(texto('Sí, seguir'));
    await t.pump();
    expect(texto('Se entendió todo'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('una sílaba sonó a otra: dice cuál y a qué', (t) async {
    oido.loOido = const LoOido(sonidos: ['nǐ', 'kǎo'], escrito: '你考');
    await abrir(t);
    await grabar(t);
    await esperar(t, () => texto('Se entendieron 1 de 2 sílabas').evaluate().isNotEmpty);
    expect(texto('好 hǎo'), findsOneWidget);
    expect(texto('sonó kǎo'), findsOneWidget);
    await t.tap(texto('好 hǎo'));
    await t.pump();
    // Otra vez: se borra hasta la siguiente grabación.
    await t.tap(texto('Otra vez'));
    await t.pump();
    expect(texto('sonó kǎo'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('casi nada se entendió: no señala sílabas', (t) async {
    oido.loOido = const LoOido(sonidos: [], escrito: '');
    await abrir(t);
    await grabar(t);
    await esperar(t, () => find.textContaining('Casi no te entendí').evaluate().isNotEmpty);
    expect(texto('no se oyó'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('lo que se oyó tarde no aparece en la línea siguiente', (t) async {
    final espera = oido.espera = Completer<void>();
    await abrir(t);
    await grabar(t);
    expect(texto('Escuchando lo que dijiste…'), findsOneWidget);
    await t.tap(texto('Sí, seguir'));
    await t.pump();
    expect(texto('是谁？'), findsOneWidget);
    espera.complete();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
    expect(texto('Se entendió todo'), findsNothing);
    expect(texto('Escuchando lo que dijiste…'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('apagado en Ajustes, o donde no se puede: se compara de oído', (t) async {
    for (final apagar in [() => Oido.activo = false, () => oido.hay = false]) {
      Oido.activo = true;
      oido.hay = true;
      apagar();
      mic.tocadas = 0;
      await abrir(t);
      await grabar(t);
      await esperar(t, () => texto('La tuya').evaluate().isNotEmpty);
      expect(oido.escuchadas, 0);
      expect(oido.preparado, 0);
      expect(texto('Escuchando lo que dijiste…'), findsNothing);
      await t.pumpWidget(const SizedBox());
    }
  });
}
