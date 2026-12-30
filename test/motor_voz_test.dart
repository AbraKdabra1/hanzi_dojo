// Ajustes › Voz: qué voz del teléfono se usa y qué pasa cuando acepta la frase
// pero no suena, cuando no contesta y cuando hay que cambiar de motor. Es lo
// que pasaba en los Huawei sin Google: palabras y oraciones mudas.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/audio.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/helpers/motor_voz.dart';
import 'package:hanzi_dojo/tema.dart';
import 'package:hanzi_dojo/widgets/ajuste_voz.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _canal = MethodChannel('flutter_tts');
const _huawei = 'com.huawei.tts';
const _oracion = '你好，我很好。';

/// De un diálogo de HSK 1: viene grabada de corrido (assets/audio/oraciones.txt).
const _grabada = '不是，她是我妹妹。';

/// Cómo se porta un motor de voz.
enum _Motor {
  /// Avisa que empieza y, un buen rato después, que termina.
  bueno,

  /// Acepta la frase y no avisa nada.
  mudo,

  /// Avisa que empieza y al instante que terminó, sin haber dicho nada.
  vacio,

  /// Acepta la frase y avisa un error.
  conError,

  /// No habla chino.
  sinChino,

  /// No contesta nada.
  colgado,
}

/// Un teléfono con estos motores; el primero es el de sus ajustes.
class _Telefono {
  _Telefono(this.motores) : actual = motores.isEmpty ? '' : motores.keys.first {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, _atender);
  }

  final Map<String, _Motor> motores;
  String actual;

  /// Lo que se le pidió decir y a quién.
  final frases = <(String, String)>[];
  final llamadas = <String>[];
  int alMismoTiempo = 0, _abiertas = 0;

  /// La frase que se está diciendo (de cualquier teléfono de las pruebas): una
  /// nueva, o callar, corta la anterior, que solo avisa que se canceló.
  static int _frase = 0;
  static bool _hablando = false;

  /// Al cambiar de motor se olvida el idioma (como en Android).
  bool enChino = false;

  Future<Object?> _atender(MethodCall llamada) async {
    llamadas.add(llamada.method);
    alMismoTiempo = alMismoTiempo > ++_abiertas ? alMismoTiempo : _abiertas;
    await Future<void>.delayed(Duration.zero);
    if (motores[actual] == _Motor.colgado) return Completer<Object?>().future;
    _abiertas--;
    switch (llamada.method) {
      case 'getEngines':
        return motores.keys.toList();
      case 'getDefaultEngine':
        return motores.isEmpty ? null : motores.keys.first;
      case 'setEngine':
        actual = llamada.arguments as String;
        enChino = false;
      case 'isLanguageAvailable':
        return motores.isNotEmpty && motores[actual] != _Motor.sinChino;
      case 'setLanguage':
        return (enChino = motores.isNotEmpty && motores[actual] != _Motor.sinChino) ? 1 : 0;
      case 'stop':
        _frase++;
        if (_hablando) unawaited(_avisar('speak.onCancel'));
        _hablando = false;
      case 'speak':
        final argumento = llamada.arguments;
        frases.add((actual, argumento is Map ? argumento['text'] as String : argumento as String));
        expect(enChino, isTrue, reason: 'se le habla en chino a una voz en otro idioma');
        unawaited(_hablar(motores[actual]!));
    }
    return 1;
  }

  Future<void> _hablar(_Motor motor) async {
    final frase = ++_frase;
    _hablando = true;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (frase != _frase) return;
    switch (motor) {
      case _Motor.bueno:
        await _avisar('speak.onStart');
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (frase != _frase) return;
        _hablando = false;
        await _avisar('speak.onComplete');
      case _Motor.vacio:
        await _avisar('speak.onStart');
        _hablando = false;
        await _avisar('speak.onComplete');
      case _Motor.conError:
        _hablando = false;
        await _avisar('speak.onError', 'Error from TextToSpeech (speak) - -4');
      case _Motor.mudo || _Motor.sinChino || _Motor.colgado:
        break;
    }
  }

  Future<void> _avisar(String metodo, [Object? datos]) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        _canal.name, _canal.codec.encodeMethodCall(MethodCall(metodo, datos)), (_) {});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Cuántas veces sonaron las grabaciones.
  late int grabaciones;

  /// Lo último que tocaron.
  late List<Clip> tocado;

  setUp(() {
    grabaciones = 0;
    tocado = const [];
    Voz.desactivada = false;
    Voz.olvidarVozDelTelefono();
    Voz.esperaArranque = const Duration(milliseconds: 300);
    MotorVoz.espera = const Duration(milliseconds: 300);
    MotorVoz.esperaMotor = const Duration(milliseconds: 400);
    Voz.grabacionesDePrueba = (clips, alCambiar) async {
      grabaciones++;
      tocado = clips;
      for (var k = 0; k < clips.length; k++) {
        alCambiar?.call(k);
      }
      return true;
    };
  });

  tearDown(() async {
    await Voz.detener();
    Voz.grabacionesDePrueba = null;
    Voz.olvidarVozDelTelefono();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, null);
  });

  group('nunca se queda muda', () {
    test('la voz que sí suena lee las oraciones, sin grabaciones', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      expect(await Voz.decir(_oracion), ResultadoVoz.vozDelTelefono);
      expect(telefono.frases, [(_huawei, _oracion)]);
      expect(grabaciones, 0);
    });

    test('las palabras grabadas no le piden nada al teléfono', () async {
      final telefono = _Telefono({_huawei: _Motor.colgado});
      expect(await Voz.decir('你好'), ResultadoVoz.grabacion);
      expect(telefono.llamadas, isEmpty);
    });

    for (final motor in [_Motor.mudo, _Motor.vacio, _Motor.conError]) {
      test('${motor.name}: suenan las grabaciones en ese mismo toque', () async {
        final telefono = _Telefono({_huawei: motor});
        Set<String>? guardados;
        MotorVoz.alCambiarMudos = (mudos) => guardados = mudos;

        expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
        expect(grabaciones, 1);
        expect(guardados, isNull, reason: 'una vez pudo ser casualidad');

        // A la segunda ya no se le vuelve a pedir, ni al abrir otra vez la app.
        expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
        expect(guardados, {_huawei});
        expect(telefono.frases.length, 2);
        expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
        expect(telefono.frases.length, 2);
        expect(grabaciones, 3);
        expect(await Voz.estado(), EstadoVoz.muda);
      });

      test('${motor.name}: también al leer un párrafo', () async {
        _Telefono({_huawei: motor});
        expect(await Voz.leerResaltando(_oracion, alSonar: (_, _) {}), isTrue);
        expect(grabaciones, 1);
      });
    }

    test('si no contesta, suenan las grabaciones y lo demás no se atora', () async {
      _Telefono({_huawei: _Motor.colgado});
      expect(await Voz.decir(_oracion).timeout(const Duration(seconds: 2)), ResultadoVoz.grabacion);
      final reloj = Stopwatch()..start();
      expect(await Voz.decir('你好').timeout(const Duration(seconds: 1)), ResultadoVoz.grabacion);
      expect(await Voz.decir(_oracion).timeout(const Duration(seconds: 1)), ResultadoVoz.grabacion);
      expect(reloj.elapsedMilliseconds, lessThan(250), reason: 'ya no se le espera');
      expect(await Voz.estado(), EstadoVoz.sinRespuesta);
      expect(grabaciones, 3);
    });

    test('si contesta tarde, se vuelve a usar', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      final lento = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canal, (l) async {
        await lento.future;
        return telefono._atender(l);
      });
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      lento.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await Voz.decir(_oracion), ResultadoVoz.vozDelTelefono);
    });

    test('un toque nuevo interrumpe al anterior y no cuenta como falla', () async {
      _Telefono({_huawei: _Motor.mudo});
      final primera = Voz.decir(_oracion);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await Voz.decir('你好'), ResultadoVoz.grabacion);
      expect(await primera, ResultadoVoz.vozDelTelefono);
      expect(grabaciones, 1, reason: 'solo la palabra');
      expect(MotorVoz.mudos, isEmpty);
    });
  });

  group('elegir la voz', () {
    test('automática: si la del teléfono no habla chino, la de Google', () async {
      final telefono = _Telefono({_huawei: _Motor.sinChino, MotorVoz.google: _Motor.bueno});
      expect(await Voz.decir(_oracion), ResultadoVoz.vozDelTelefono);
      expect(telefono.frases, [(MotorVoz.google, _oracion)]);
      expect(telefono.alMismoTiempo, 1, reason: 'flutter_tts no aguanta dos peticiones mientras cambia de motor');
    });

    test('automática: si la del teléfono no suena, después se usa la de Google', () async {
      final telefono = _Telefono({_huawei: _Motor.mudo, MotorVoz.google: _Motor.bueno});
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(await Voz.decir(_oracion), ResultadoVoz.vozDelTelefono);
      expect(telefono.frases.last.$1, MotorVoz.google);
    });

    test('la del teléfono es solo la del teléfono', () async {
      final telefono = _Telefono({_huawei: _Motor.sinChino, MotorVoz.google: _Motor.bueno});
      Voz.elegir(FuenteVoz.telefono);
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(telefono.frases, isEmpty);
      expect(await Voz.estado(), EstadoVoz.sinChino);
    });

    test('la de Google, aunque el teléfono tenga elegida otra', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno, MotorVoz.google: _Motor.bueno});
      Voz.elegir(FuenteVoz.google);
      await Voz.decir(_oracion);
      expect(telefono.frases, [(MotorVoz.google, _oracion)]);
      // Y de regreso.
      Voz.elegir(FuenteVoz.telefono);
      await Voz.decir(_oracion);
      expect(telefono.frases.last.$1, _huawei);
    });

    test('la de Google sin instalar: las grabaciones, y se dice por qué', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      Voz.elegir(FuenteVoz.google);
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(telefono.frases, isEmpty);
      expect(await Voz.estado(), EstadoVoz.noInstalada);
    });

    test('solo las grabaciones: al teléfono no se le pide nada', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      Voz.elegir(FuenteVoz.grabaciones);
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(await Voz.leerResaltando(_oracion, alSonar: (_, _) {}), isTrue);
      expect(telefono.llamadas, isEmpty);
      expect(await Voz.estado(), EstadoVoz.apagada);
    });

    test('un teléfono sin ninguna voz', () async {
      _Telefono({});
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(await Voz.estado(), EstadoVoz.noInstalada);
    });

    test('si Android cerró el motor, se vuelve a preparar en chino', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      await Voz.decir(_oracion);
      telefono.motores[_huawei] = _Motor.sinChino; // no acepta el idioma…
      final llamadas = telefono.llamadas.length;
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(telefono.llamadas.skip(llamadas), contains('setEngine'));
      telefono.motores[_huawei] = _Motor.bueno; // …y al abrirlo de nuevo, sí
      Voz.elegir(FuenteVoz.telefono);
      expect(await Voz.decir(_oracion), ResultadoVoz.vozDelTelefono);
    });
  });

  group('las oraciones grabadas de corrido', () {
    bool deCorrido() => tocado.length == 1 && tocado.single.ruta.startsWith('assets/audio/oraciones/');

    test('suenan antes que la voz del teléfono, y se marca la oración completa', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      expect(await Voz.decir(_grabada), ResultadoVoz.grabacion);
      expect(deCorrido(), isTrue);
      tocado = const [];
      final marcas = <(int, int)>[];
      expect(await Voz.leerResaltando(_grabada, alSonar: (a, b) => marcas.add((a, b))), isTrue);
      expect(deCorrido(), isTrue);
      expect(marcas, [(0, _grabada.runes.length), (-1, -1)]);
      expect(telefono.llamadas.where((l) => l != 'stop'), isEmpty);
    });

    test('una lectura suena oración por oración, con sus pausas', () async {
      _Telefono({_huawei: _Motor.bueno});
      const otra = '我在一家电脑公司工作。';
      final marcas = <(int, int)>[];
      const n = _grabada.length, m = otra.length;
      expect(await Voz.leerResaltando('$_grabada$otra$_grabada', alSonar: (a, b) => marcas.add((a, b))), isTrue);
      expect(tocado.where((c) => !c.esPausa).map((c) => c.ruta), everyElement(startsWith('assets/audio/oraciones/')));
      expect(tocado.map((c) => c.esPausa), [false, true, false, true, false]);
      expect(marcas, [(0, n), (n, n + m), (n + m, 2 * n + m), (-1, -1)]);
      // Si falta una, todo lo dice la voz del teléfono.
      tocado = const [];
      expect(await Voz.decir('谢谢！$_oracion'), ResultadoVoz.vozDelTelefono);
      expect(tocado, isEmpty);
    });

    test('también con «Solo las grabaciones»', () async {
      _Telefono({_huawei: _Motor.bueno});
      Voz.elegir(FuenteVoz.grabaciones);
      expect(await Voz.decir(_grabada), ResultadoVoz.grabacion);
      expect(deCorrido(), isTrue);
      expect(await Voz.decir(AjusteVoz.frase, pinyin: AjusteVoz.pinyin, probando: true), ResultadoVoz.grabacion);
      expect(deCorrido(), isTrue, reason: 'la frase de prueba');
    });

    test('si elegiste la voz del teléfono, esa va primero', () async {
      final telefono = _Telefono({_huawei: _Motor.bueno});
      Voz.elegir(FuenteVoz.telefono);
      expect(await Voz.decir(_grabada), ResultadoVoz.vozDelTelefono);
      expect(telefono.frases, [(_huawei, _grabada)]);
      expect(grabaciones, 0);
    });

    test('y si esa no suena, la grabada', () async {
      _Telefono({_huawei: _Motor.mudo});
      Voz.elegir(FuenteVoz.telefono);
      expect(await Voz.decir(_grabada), ResultadoVoz.grabacion);
      expect(deCorrido(), isTrue);
      tocado = const [];
      expect(await Voz.leerResaltando(_grabada, alSonar: (_, _) {}), isTrue);
      expect(deCorrido(), isTrue);
    });

    test('lo que ya dice una persona completo no cambia; en un diálogo, cada quien con su voz', () async {
      _Telefono({});
      const gracias = '谢谢！';
      await Voz.decir(gracias);
      expect(tocado.single.ruta, startsWith('assets/audio/palabras/'));
      await Voz.leerResaltando(gracias, alSonar: (_, _) {});
      expect(deCorrido(), isTrue);
      await Voz.decir('你们好！'); // 你们 y 好 están, pero por separado
      expect(deCorrido(), isTrue);
    });
  });

  group('Probar', () {
    test('descarta de una vez la que no suena y sigue con la otra', () async {
      final telefono = _Telefono({_huawei: _Motor.mudo, MotorVoz.google: _Motor.bueno});
      expect(await Voz.decir(_oracion, probando: true), ResultadoVoz.vozDelTelefono);
      expect(telefono.frases.map((f) => f.$1), [_huawei, MotorVoz.google]);
      expect(grabaciones, 0);
      expect(MotorVoz.mudos, {_huawei});
    });

    test('le da otra oportunidad a una que no había sonado', () async {
      _Telefono({_huawei: _Motor.bueno});
      MotorVoz.mudos = {_huawei};
      expect(await Voz.decir(_oracion), ResultadoVoz.grabacion);
      expect(await Voz.decir(_oracion, probando: true), ResultadoVoz.vozDelTelefono);
      expect(MotorVoz.mudos, isEmpty);
    });

    test('encuentra una recién instalada', () async {
      final telefono = _Telefono({_huawei: _Motor.sinChino});
      Voz.elegir(FuenteVoz.google);
      expect(await Voz.decir(_oracion, probando: true), ResultadoVoz.grabacion);
      telefono.motores[MotorVoz.google] = _Motor.bueno;
      expect(await Voz.decir(_oracion, probando: true), ResultadoVoz.vozDelTelefono);
    });

    test('termina aunque ninguna sirva o no contesten', () async {
      _Telefono({_huawei: _Motor.mudo, MotorVoz.google: _Motor.vacio});
      expect(await Voz.decir(_oracion, probando: true).timeout(const Duration(seconds: 3)), ResultadoVoz.grabacion);
      Voz.olvidarVozDelTelefono();
      _Telefono({_huawei: _Motor.colgado});
      expect(await Voz.decir(_oracion, probando: true).timeout(const Duration(seconds: 3)), ResultadoVoz.grabacion);
    });
  });

  group('Ajustes › Voz', () {
    late BaseDatos base;
    late Repositorio repo;
    late Directory carpeta;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      carpeta = await Directory.systemTemp.createTemp('voz_test');
      base = await BaseDatos.abrir(
        carpeta: carpeta.path,
        cargarContenido: () async => ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes()),
      );
      repo = Repositorio(base);
    });

    tearDown(() async {
      await base.db.close();
      await carpeta.delete(recursive: true);
    });

    test('se guarda la elegida; quien tenía apagada la voz al leer, sigue con las grabaciones', () async {
      expect(await repo.fuenteVoz(), FuenteVoz.automatica);
      await base.guardarAjuste('voz_telefono_lectura', '0');
      expect(await repo.fuenteVoz(), FuenteVoz.grabaciones);
      await repo.guardarFuenteVoz(FuenteVoz.google);
      expect(await repo.fuenteVoz(), FuenteVoz.google);

      expect(await repo.vocesMudas(), isEmpty);
      await repo.guardarVocesMudas({'', _huawei});
      expect(await repo.vocesMudas(), {'', _huawei});
      final otroDia = DateTime.now().add(const Duration(days: 8));
      expect(await repo.vocesMudas(ahora: otroDia), isEmpty, reason: 'a la semana, otra oportunidad');
      await repo.guardarVocesMudas({});
      expect(await repo.vocesMudas(), isEmpty);
    });

    testWidgets('elegir la de Google sin tenerla: dice qué hacer', (tester) async {
      await tester.runAsync(() async {
        _Telefono({_huawei: _Motor.bueno});
        await tester.pumpWidget(DatosApp(
          repo: repo,
          child: MaterialApp(
            theme: temaHanziDojo(),
            home: const Scaffold(body: SingleChildScrollView(child: AjusteVoz())),
          ),
        ));
        Future<void> hasta(Finder que) async {
          for (var i = 0; i < 60 && que.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            await tester.pump();
          }
          expect(que, findsOneWidget);
        }

        await hasta(find.textContaining('teléfono: Huawei.'));
        expect(find.text('Ver en Google Play'), findsNothing);

        await tester.tap(find.text('Voz de Google'));
        await hasta(find.textContaining('Es una app aparte'));
        expect(find.text('Ver en Google Play'), findsOneWidget);
        expect(find.text('Ajustes de voz'), findsOneWidget);
        expect(await repo.fuenteVoz(), FuenteVoz.google);
        expect(grabaciones, 1, reason: 'se oye algo de todos modos');

        await tester.tap(find.text('Voz del teléfono'));
        await hasta(find.textContaining('Sonó la voz de Huawei.'));
        expect(find.text('Ver en Google Play'), findsNothing);
      });
    });
  });
}
