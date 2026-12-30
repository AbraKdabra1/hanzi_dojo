// Reconocer lo que dices: qué se entendió y qué no (helpers/oido.dart), y los
// dos modelos de verdad con dos grabaciones (plataforma/oido_sherpa.dart).
//   flutter test test/oido_test.dart

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/helpers/oido.dart';
import 'package:hanzi_dojo/helpers/tono_voz.dart';
import 'package:hanzi_dojo/plataforma/oido_sherpa.dart';
import 'package:path/path.dart' as p;

final _lecturas = Audio.leerLecturas(File('assets/audio/lecturas.txt').readAsStringSync());

Revision _revisar(String chino, String pinyin, String sono, [String escrito = '']) {
  final silabas = pinyin.split(' ').map((s) => s == '_' ? '' : s).toList();
  final oido = LoOido(sonidos: sono.isEmpty ? const [] : sono.split(' '), escrito: escrito);
  return Revision.de(chino, silabas, oido, _lecturas)!;
}

/// "是:otra(sì) 吗:tono(má)"
String _marcadas(String chino, Revision r) => [
      for (final s in r.porMejorar)
        '${String.fromCharCode(chino.runes.elementAt(s.posicion))}:${s.juicio.name}${s.sono == null ? '' : '(${s.sono})'}',
    ].join(' ');

VozGrabada _wav(String nombre) {
  final b = File('test/fixtures/$nombre').readAsBytesSync();
  final datos = Uint8List.fromList(b.sublist(44));
  return VozGrabada(datos.buffer.asInt16List(), ByteData.sublistView(b).getUint32(24, Endian.little));
}

/// El programa del reconocimiento para esta computadora, de donde pub lo bajó.
String? _biblioteca() {
  final sistema = Platform.isWindows ? 'windows' : 'linux';
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
  for (final paquete in config['packages'] as List) {
    if (paquete['name'] != 'sherpa_onnx_$sistema') continue;
    final raiz = Uri.parse('${paquete['rootUri']}/').toFilePath();
    for (final f in Directory(p.join(raiz, sistema)).listSync(recursive: true)) {
      if (f.path.contains('x64') && p.basename(f.path).contains('sherpa-onnx-c-api')) return p.dirname(f.path);
    }
  }
  return null;
}

void main() {
  group('qué se entendió', () {
    test('las partes del modelo forman sílabas; lo que no es chino se salta', () {
      expect(LoOido.juntar(['w', 'ǒ', 'AA1', 'K', 'sh', 'ì', 'ér', 'l', 'üè']), ['wǒ', 'shì', 'ér', 'lüè']);
    });

    test('todo bien', () {
      final r = _revisar('你好！', 'nǐ hǎo _', 'ní hǎo');
      expect(r.completa, isTrue);
      expect(r.porMejorar, isEmpty, reason: 'tercero antes de tercero suena segundo');
    });

    test('sonó a otra sílaba: dice a cuál', () {
      final r = _revisar('你是谁？', 'nǐ shì shéi _', 'nǐ sì shéi', '你四谁');
      expect((r.entendidas, r.silabas.length), (2, 3));
      expect(_marcadas('你是谁？', r), '是:otra(sì)');
    });

    test('si uno de los dos lo entendió, está bien', () {
      expect(_revisar('你是谁？', 'nǐ shì shéi _', 'nǐ shì wéi', '你是谁').porMejorar, isEmpty);
      expect(_revisar('他是谁？', 'tā shì shéi _', 'tā shì shuí', '').completa, isTrue);
      // Otro carácter que suena igual también vale.
      expect(_revisar('她喝茶。', 'tā hē chá _', '', '他喝茶').completa, isTrue);
    });

    test('entendida por el contexto, pero con una confusión típica: se avisa', () {
      for (final (sono, marca) in [('sì', '是:casi(sì)'), ('xì', '是:casi(xì)'), ('dì', '')]) {
        final r = _revisar('你是谁？', 'nǐ shì shéi _', 'nǐ $sono shéi', '你是谁');
        expect(r.completa, isTrue);
        expect(_marcadas('你是谁？', r), marca);
      }
      expect(_marcadas('新', _revisar('新', 'xīn', 'xīng', '新')), '新:casi(xīng)');
    });

        test('el tono se dice aparte y no quita la sílaba', () {
      final r = _revisar('我喝茶。', 'wǒ hē chá _', 'wǒ hè chā', '我喝茶');
      expect(r.completa, isTrue);
      expect(_marcadas('我喝茶。', r), '喝:tono(hè) 茶:tono(chā)');
    });

    test('一, 不 y el tono neutro cambian al hablar: no se marcan', () {
      expect(_revisar('一个', 'yī gè', 'yí ge').porMejorar, isEmpty);
      expect(_revisar('不是', 'bù shì', 'bú shì').porMejorar, isEmpty);
      expect(_revisar('好吗', 'hǎo ma', 'hǎo mā').porMejorar, isEmpty);
      // El tercero, antes de otra sílaba solo baja, y al final sube.
      expect(_revisar('打破', 'dǎ pò', 'dà pò').porMejorar, isEmpty);
      expect(_revisar('喝水', 'hē shuǐ', 'hē shuí').porMejorar, isEmpty);
    });

    test('lo que no se oyó y lo que sobra', () {
      final r = _revisar('我喝茶。', 'wǒ hē chá _', 'èn wǒ chá', '');
      expect(_marcadas('我喝茶。', r), '喝:nada');
    });

    test('la 儿 de erhua no tiene sílaba propia', () {
      expect(_revisar('在哪儿？', 'zài nǎ r _', 'zài nǎ').completa, isTrue);
      expect(_revisar('在哪儿？', 'zài nǎr _ _', 'zài nǎ ér').completa, isTrue);
    });

    test('una palabra corta que sonó a otra sí se señala', () {
      final r = _revisar('转卷', 'zhuǎn juǎn', 'zuǎn jiǎn', '钻剪');
      expect(r.casiNada, isFalse);
      expect(_marcadas('转卷', r), '转:otra(zuǎn) 卷:otra(jiǎn)');
      expect(_revisar('冷', 'lěng', '', '').casiNada, isTrue);
    });

    test('ruido u otra frase: casi nada', () {
      expect(_revisar('我想去北京。', 'wǒ xiǎng qù běi jīng _', 'ā', '').casiNada, isTrue);
      expect(_revisar('我想去北京。', 'wǒ xiǎng qù běi jīng _', '', '').casiNada, isTrue);
    });
  });

  test('los dos modelos entienden una frase y oyen una sílaba cambiada', () async {
    final biblioteca = _biblioteca();
    expect(biblioteca, isNotNull);
    // Windows trae su propio onnxruntime, más viejo: primero, el del paquete.
    if (Platform.isWindows) DynamicLibrary.open(p.join(biblioteca!, 'onnxruntime.dll'));
    final oido = OidoSherpa(carpeta: p.absolute('assets/oido'), biblioteca: biblioteca);
    addTearDown(oido.soltar);
    expect(oido.sePuede, isTrue);

    final bien = await oido.escuchar(_wav('voz_cong_na_tian_qi.wav'));
    const frase = '从那天起，我每个周日都去，现在已经坚持了一年。';
    final silabas = 'cóng nà tiān qǐ _ wǒ měi gè zhōu rì dōu qù _ xiàn zài yǐ jīng jiān chí le yī nián _';
    final r = Revision.de(frase, silabas.split(' ').map((s) => s == '_' ? '' : s).toList(), bien!, _lecturas)!;
    expect((r.entendidas, r.silabas.length), (20, 20), reason: '${bien.sonidos} ${bien.escrito}');

    // «你的手机是哪个？» dicha con «sì» en lugar de «shì».
    final mal = await oido.escuchar(_wav('voz_si_por_shi.wav'));
    const pregunta = '你的手机是哪个？';
    final m = Revision.de(pregunta, ['nǐ', 'de', 'shǒu', 'jī', 'shì', 'nǎ', 'ge', ''], mal!, _lecturas)!;
    // Según el volumen, el de los caracteres lo entiende por el contexto o no.
    expect(_marcadas(pregunta, m), anyOf('是:casi(sì)', '是:otra(sì)'), reason: '${mal.sonidos} ${mal.escrito}');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
