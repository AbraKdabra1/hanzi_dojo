// La voz del teléfono al leer de corrido: qué pasa cuando termina bien y
// cuando se queda callada a media oración (se vio en el simulador de iPhone).

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';

const _canal = MethodChannel('flutter_tts');
const _texto = '你好，我很好。';
const _pinyin = ['nǐ', 'hǎo', '', 'wǒ', 'hěn', 'hǎo', ''];

/// El teléfono avisa [metodo] a la app.
Future<void> _avisar(String metodo, [Object? datos]) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      _canal.name, _canal.codec.encodeMethodCall(MethodCall(metodo, datos)), (_) {});
}

Future<void> _espera(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// Una voz que dice las palabras que empiezan en [palabras] y, si [termina],
/// avisa que acabó.
void _vozDelTelefono({required List<int> palabras, required bool termina}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, (llamada) async {
    if (llamada.method == 'isLanguageAvailable') return true;
    if (llamada.method == 'speak') {
      final argumento = llamada.arguments;
      final texto = argumento is Map ? argumento['text'] as String : argumento as String;
      () async {
        await _espera(20);
        await _avisar('speak.onStart');
        for (final i in palabras) {
          await _avisar('speak.onProgress',
              {'text': texto, 'start': '$i', 'end': '${i + 1}', 'word': texto.substring(i, i + 1)});
          await _espera(80);
        }
        if (termina) await _avisar('speak.onComplete');
      }();
    }
    return 1;
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<(int, int)> sonaron;
  late List<String> grabaciones;

  Future<bool> leer() => Voz.leerResaltando(_texto, pinyin: _pinyin, rapidez: 1.25, alSonar: (inicio, fin) {
        if (inicio >= 0) sonaron.add((inicio, fin));
      });

  setUp(() {
    sonaron = [];
    grabaciones = [];
    Voz.desactivada = false;
    Voz.olvidarVozDelTelefono();
    Voz.grabacionesDePrueba = (clips, alCambiar) async {
      for (var k = 0; k < clips.length; k++) {
        if (!clips[k].esPausa) grabaciones.add('${clips[k]}');
        alCambiar?.call(k);
      }
      return true;
    };
  });

  tearDown(() {
    Voz.grabacionesDePrueba = null;
    Voz.olvidarVozDelTelefono();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, null);
  });

  test('si lee todo, no se tocan grabaciones', () async {
    _vozDelTelefono(palabras: [0, 1, 3, 4, 5], termina: true);
    expect(await leer(), isTrue);
    expect(sonaron.map((s) => s.$1), [0, 1, 3, 4, 5]);
    expect(grabaciones, isEmpty);
  });

  test('si se queda callada a media oración, siguen las grabaciones desde ahí', () async {
    _vozDelTelefono(palabras: [0, 1], termina: false);
    final reloj = Stopwatch()..start();
    expect(await leer(), isTrue);
    expect(sonaron.take(2), [(0, 1), (1, 2)]);
    expect(sonaron.map((s) => s.$1), containsAll([0, 3]));
    expect(sonaron.last.$2, 6, reason: 'se lee hasta el final');
    expect(sonaron.skip(2).every((s) => s.$2 > 1), isTrue, reason: 'no vuelve a empezar: $sonaron');
    expect(reloj.elapsedMilliseconds, lessThan(5000));

    // En esta sesión ya no se le vuelve a pedir que lea.
    sonaron.clear();
    grabaciones.clear();
    expect(await leer(), isTrue);
    expect(grabaciones, isNotEmpty);
    expect(sonaron.first.$1, 0);
  });

  test('si solo le faltó avisar que terminó, no se repite nada', () async {
    _vozDelTelefono(palabras: [0, 1, 3, 4, 5], termina: false);
    expect(await leer(), isTrue);
    expect(sonaron.map((s) => s.$1), [0, 1, 3, 4, 5]);
    expect(grabaciones, isEmpty);
  });

  test('si algo la interrumpe, no siguen las grabaciones', () async {
    _vozDelTelefono(palabras: [0, 1], termina: false);
    final lectura = leer();
    await _espera(400);
    await Voz.detener();
    expect(await lectura, isFalse);
    expect(grabaciones, isEmpty);
  });
}
