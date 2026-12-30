// Capturas de las pantallas principales, en tema claro y oscuro.
//
// No compara nada: dibuja cada pantalla con la base real y las fuentes reales
// y guarda un PNG en build/capturas/. Sirve para revisar cómo se ve la app
// sin abrirla en un teléfono (CI las publica en la rama ci-registros).
//
// Solo corre si se pide (para que `flutter test` siga siendo rápido):
//   CAPTURAS=1 flutter test test/capturas_test.dart
// o solo algunas, por el principio de su nombre:
//   CAPTURAS=01_,04 flutter test test/capturas_test.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/camino.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/desde_cero.dart';
import 'package:hanzi_dojo/datos/logros.dart';
import 'package:hanzi_dojo/datos/pares.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_camino.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/resumen_beta.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/actualizaciones.dart';
import 'package:hanzi_dojo/helpers/instalador.dart';
import 'package:hanzi_dojo/helpers/motor_voz.dart';
import 'package:hanzi_dojo/idioma.dart';
import 'package:hanzi_dojo/painters/geometria.dart';
import 'package:hanzi_dojo/painters/rama_ciruelo.dart';
import 'package:hanzi_dojo/helpers/oido.dart';
import 'package:hanzi_dojo/plataforma/microfono.dart';
import 'package:hanzi_dojo/plataforma/oido.dart';
import 'package:hanzi_dojo/plataforma/red.dart';
import 'package:hanzi_dojo/screens/pantalla_ajustes.dart';
import 'package:hanzi_dojo/screens/pantalla_bateria.dart';
import 'package:hanzi_dojo/screens/pantalla_biblioteca.dart';
import 'package:hanzi_dojo/screens/pantalla_bienvenida.dart';
import 'package:hanzi_dojo/screens/pantalla_buscar_dibujo.dart';
import 'package:hanzi_dojo/screens/pantalla_compartir.dart';
import 'package:hanzi_dojo/screens/pantalla_creditos.dart';
import 'package:hanzi_dojo/screens/pantalla_desde_cero.dart';
import 'package:hanzi_dojo/screens/pantalla_errores.dart';
import 'package:hanzi_dojo/screens/pantalla_escucha.dart';
import 'package:hanzi_dojo/screens/pantalla_estadisticas.dart';
import 'package:hanzi_dojo/screens/pantalla_estudio.dart';
import 'package:hanzi_dojo/screens/pantalla_examen.dart';
import 'package:hanzi_dojo/screens/pantalla_familia_radical.dart';
import 'package:hanzi_dojo/screens/pantalla_decir_frases.dart';
import 'package:hanzi_dojo/screens/pantalla_frases.dart';
import 'package:hanzi_dojo/datos/frases.dart';
import 'package:hanzi_dojo/widgets/tarjeta_dialogo.dart';
import 'package:hanzi_dojo/screens/pantalla_guiones.dart';
import 'package:hanzi_dojo/screens/pantalla_inicio.dart';
import 'package:hanzi_dojo/screens/pantalla_lectura.dart';
import 'package:hanzi_dojo/screens/pantalla_libro.dart';
import 'package:hanzi_dojo/screens/pantalla_logros.dart';
import 'package:hanzi_dojo/screens/pantalla_pares.dart';
import 'package:hanzi_dojo/screens/pantalla_parte_oral.dart';
import 'package:hanzi_dojo/screens/pantalla_paso.dart';
import 'package:hanzi_dojo/screens/pantalla_pinyin.dart';
import 'package:hanzi_dojo/screens/pantalla_practica.dart';
import 'package:hanzi_dojo/screens/pantalla_radicales.dart';
import 'package:hanzi_dojo/screens/pantalla_resumen_beta.dart';
import 'package:hanzi_dojo/screens/pantalla_seleccion.dart';
import 'package:hanzi_dojo/screens/pantalla_sesion.dart';
import 'package:hanzi_dojo/screens/pantalla_teclado.dart';
import 'package:hanzi_dojo/screens/pantalla_temas.dart';
import 'package:hanzi_dojo/screens/pantalla_tonos.dart';
import 'package:hanzi_dojo/screens/pantalla_tu_tono.dart';
import 'package:hanzi_dojo/screens/pantalla_unidad.dart';
import 'package:hanzi_dojo/screens/pantalla_vocabulario.dart';
import 'package:hanzi_dojo/tema.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/ejercicio.dart';
import 'package:hanzi_dojo/widgets/comunes.dart';
import 'package:hanzi_dojo/widgets/fondo_tinta.dart';
import 'package:hanzi_dojo/widgets/lienzo_escritura.dart';
import 'package:hanzi_dojo/widgets/logro_dialogo.dart';
import 'package:hanzi_dojo/widgets/preguntas_comprension.dart';
import 'package:hanzi_dojo/widgets/tarjeta_escribir.dart';
import 'package:hanzi_dojo/widgets/tarjeta_frase.dart';
import 'package:hanzi_dojo/widgets/tarjeta_parrafo.dart';
import 'package:hanzi_dojo/widgets/tarjeta_pregunta.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ayudas.dart';

final _pedidas = Platform.environment.containsKey('CAPTURAS');

/// ¿Se pidió esta captura? («1» = todas).
bool _toca(String nombre) {
  final cuales = Platform.environment['CAPTURAS'] ?? '';
  return cuales == '1' || cuales.split(',').any((c) => c.isNotEmpty && nombre.startsWith(c));
}

final _clave = GlobalKey();

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

Future<void> _cargarFuentes() async {
  final noto = FontLoader('NotoSansSC');
  for (final peso in ['Regular', 'Medium', 'Bold']) {
    noto.addFont(rootBundle.load('assets/fonts/NotoSansSC-$peso.ttf'));
  }
  await noto.load();
  // Emojis (en CI: paquete fonts-noto-color-emoji). En el teléfono los pone Android.
  final emojis = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
  if (emojis.existsSync()) {
    final cargador = FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(emojis.readAsBytesSync())));
    await cargador.load();
  }
  // Íconos de Material: vienen con Flutter.
  final artefactos = File(Platform.resolvedExecutable).parent.parent.parent;
  final iconos = File('${artefactos.path}/material_fonts/MaterialIcons-Regular.otf');
  if (iconos.existsSync()) {
    final cargador = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(iconos.readAsBytesSync())));
    await cargador.load();
  }
}

/// Dibuja con el "dedo" un trazo del lienzo, siguiendo su mediana.
Future<void> _trazar(WidgetTester t, int cual, {bool alReves = false}) async {
  final lienzo = find.byType(LienzoEscritura);
  final mediana = t.widget<LienzoEscritura>(lienzo).medianas[cual];
  final puntos = alReves ? mediana.reversed.toList() : mediana;
  final origen = t.getTopLeft(lienzo), tamano = t.getSize(lienzo);
  Offset aPantalla(Offset p) => origen + GeometriaLienzo.aLienzo(p, tamano);
  final gesto = await t.startGesture(aPantalla(puntos.first));
  for (var i = 1; i < puntos.length; i++) {
    for (var j = 1; j <= 6; j++) {
      await gesto.moveTo(aPantalla(Offset.lerp(puntos[i - 1], puntos[i], j / 6)!));
      await t.pump(const Duration(milliseconds: 8));
    }
  }
  await gesto.up();
  await t.pump(const Duration(milliseconds: 400));
}

/// En una sesión o un paso: pasa tarjetas (enseñadas o contestadas) hasta una
/// [tipo].
Future<void> _avanzarHasta(WidgetTester t, Type tipo) async {
  Future<void> esperar() async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (var i = 0; i < 12 && find.byType(tipo).evaluate().isEmpty; i++) {
    if (find.byType(TarjetaEscribir).evaluate().isNotEmpty) {
      t.widget<LienzoEscritura>(find.byType(LienzoEscritura)).onCompletado(0);
      await t.pump();
    } else if (find.text('Mostrar').evaluate().isNotEmpty) {
      await t.tap(find.text('Mostrar'));
      await t.pump();
    }
    await t.tap(find.text(find.text('Siguiente').evaluate().isNotEmpty ? 'Siguiente' : 'Medio'));
    await esperar();
  }
}

/// Escribe el carácter entero.
Future<void> _escribir(WidgetTester t) async {
  final trazos = t.widget<LienzoEscritura>(find.byType(LienzoEscritura)).medianas.length;
  for (var i = 0; i < trazos; i++) {
    await _trazar(t, i);
  }
}

/// El tema de la app con la fuente de emojis como respaldo (solo en pruebas).
ThemeData _conEmojis(ThemeData tema) => tema.copyWith(
      textTheme: tema.textTheme.apply(fontFamilyFallback: const ['NotoColorEmoji']),
    );

void main() {
  late Directory carpeta;
  late BaseDatos base;
  late Repositorio repo;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    carpeta = await Directory.systemTemp.createTemp('hanzi_dojo_capturas');
    base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
    repo = Repositorio(base);
  });

  tearDownAll(() async {
    await base.cerrar();
    await carpeta.delete(recursive: true);
  });

  /// Muestra [pantalla], deja que cargue sus datos (consultas reales) y guarda
  /// la captura como build/capturas/[nombre]_{claro,oscuro}.png ([escala] 2 =
  /// 720 × 1600; 3 = la resolución completa, 1080 × 2400). Con [alMomento] no
  /// espera después de [accion] (para lo que se mueve).
  Future<void> capturar(WidgetTester tester, String nombre, Widget pantalla,
      {Future<void> Function(WidgetTester)? accion,
      double escala = 2,
      bool soloClaro = false,
      bool alMomento = false}) async {
    if (!_toca(nombre)) return;
    for (final oscuro in soloClaro ? [false] : [false, true]) {
      await tester.pumpWidget(RepaintBoundary(
        key: _clave,
        child: DatosApp(
          repo: repo,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _conEmojis(temaHanziDojo(oscuro ? Brightness.dark : Brightness.light)),
            home: pantalla,
          ),
        ),
      ));
      // Las consultas a la base son asíncronas de verdad: se les da tiempo.
      Future<void> esperar() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await esperar();
      if (accion != null) {
        await accion(tester);
        if (!alMomento) await esperar();
      }
      final caja = tester.renderObject<RenderRepaintBoundary>(find.byKey(_clave));
      await tester.runAsync(() async {
        final imagen = await caja.toImage(pixelRatio: escala);
        final png = await imagen.toByteData(format: ui.ImageByteFormat.png);
        final archivo = File('build/capturas/${nombre}_${oscuro ? 'oscuro' : 'claro'}.png');
        archivo.parent.createSync(recursive: true);
        archivo.writeAsBytesSync(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox()); // apaga relojes de la pantalla
    }
  }

  testWidgets('capturas de las pantallas principales', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // ~ Huawei Pura 70
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/energia'),
        (llamada) async {
      if (llamada.method == 'bateria') {
        return {'nivel': 64, 'corriente': -380000, 'contador': 3136000, 'cargando': false, 'temperatura': 318, 'tasa': 60.0};
      }
      if (llamada.method == 'ahorro') return false;
      return null;
    });

    Voz.desactivada = true; // en la computadora no hay reproductor de audio
    await tester.runAsync(() async {
      await _cargarFuentes();
      await SpritesCiruelo.cargar();
    });

    // Datos que necesitan algunas pantallas.
    final (libro, capitulos, idHao, temas, guion) = (await tester.runAsync(() async {
      final libros = await repo.libros();
      final libro = libros.first;
      final capitulos = await repo.capitulos(libro);
      final hao = await repo.caracterPorTexto('好');
      return (libro, capitulos, hao!.id, await repo.temas(), (await repo.guiones(2)).first);
    }))!;

    // El tutorial de la primera vez: la portada y la última pantalla.
    final oido = OidoDeMentira(null);
    Oido.actual = oido;
    await tester.runAsync(Voz.lecturas);
    await capturar(tester, '00a_bienvenida', const PantallaBienvenida());
    await capturar(tester, '00b_primer_caracter', const PantallaBienvenida(), accion: (t) async {
      for (var i = 1; i < PantallaBienvenida.paginas; i++) {
        await t.tap(find.text('Siguiente'));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
      }
    });
    // Luego, la pregunta de «Chino desde cero».
    await capturar(tester, '00c_desde_cero_pregunta', const PantallaComenzarDesdeCero());
    // Para las demás capturas, ya visto y omitido (si no, el inicio lo
    // abriría encima).
    await tester.runAsync(() async {
      await repo.marcarTutorialVisto();
      await repo.elegirDesdeCero(false);
    });

    // Aviso de versión nueva: el teléfono dice que tiene la beta 2 y "GitHub"
    // responde que ya salió la 3 (sin internet de verdad).
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hanzi_dojo/archivos'),
        (llamada) async {
      if (llamada.method == 'info') {
        return {
          'version': '2.1.0-beta.2',
          'compilacion': '4',
          'modelo': 'HUAWEI Pura 70',
          'android': '12 (API 31)',
          'abis': 'arm64-v8a,armeabi-v7a',
        };
      }
      return null;
    });
    Actualizaciones.consultar = (_) async => jsonEncode([
          {
            'tag_name': 'v2.1.0-beta.3',
            'prerelease': true,
            'draft': false,
            'html_url': 'https://github.com/AbraKdabra1/hanzi_dojo/releases/tag/v2.1.0-beta.3',
            'assets': [
              {
                'name': 'Meizi_Hanzi_2.1.0-beta.3_arm64.apk',
                'browser_download_url': 'https://github.com/descarga/arm64.apk',
                'size': 67731702,
                'digest': 'sha256:${'0f' * 32}',
              },
            ],
          },
        ]);
    await tester.runAsync(() async {
      await repo.guardarAvisarVersiones(true);
      await repo.guardarResultadoTutorial('escrito');
      await repo.reportarTrazo(TrazoReportado(
        caracter: '人',
        indice: 1,
        alReves: false,
        conSilueta: true,
        momento: DateTime(2026, 10, 9, 20),
        puntos: const [Offset(520, 560), Offset(640, 380), Offset(830, 140)],
      ));
    });
    // Ya leyó el primer capítulo: el inicio dice por dónde sigue.
    await tester.runAsync(() => base.db.insert('lectura', {
          'libro': libro.clave,
          'capitulo': 1,
          'momento': DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400,
        }));
    // El camino recién empezado y, después, por la unidad 9, con una que se
    // está olvidando.
    await capturar(tester, '01_inicio', const PantallaInicio());
    late final Camino camino;
    await tester.runAsync(() async {
      await terminarCamino(base, hasta: 108);
      final hace = DateTime.now().subtract(const Duration(days: 40));
      for (final p in (await repo.contenidoDeUnidad(107)).palabras) {
        await repo.registrarPalabra(p, Calificacion.medio, ahora: hace);
      }
      await repo.terminarPaso(109, PasoUnidad.oir);
      await repo.terminarPaso(109, PasoUnidad.palabras);
      camino = await repo.camino();
    });
    final unidad = camino.unidades.firstWhere((u) => u.id == 109);
    await capturar(tester, '01b_camino', const PantallaInicio());
    await capturar(tester, '01c_unidad', PantallaUnidad(unidad: unidad));
    await capturar(tester, '01d_unidad_olvidada', PantallaUnidad(unidad: camino.unidades.firstWhere((u) => u.id == 107)));
    PantallaPaso paso(PasoUnidad p) => PantallaPaso(unidad: unidad, paso: p);
    await capturar(tester, '01e_paso_oir', paso(PasoUnidad.oir));
    await capturar(tester, '01e2_velocidad', paso(PasoUnidad.oir), accion: (t) async {
      await t.tap(find.text('1×'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    });
    await capturar(tester, '01f_paso_palabras', paso(PasoUnidad.palabras), accion: (t) => _avanzarHasta(t, TarjetaPregunta));
    await capturar(tester, '01g_paso_armar', paso(PasoUnidad.armar));
    await capturar(tester, '01h_paso_decir', paso(PasoUnidad.decir));
    // Ya grabada: los botones para compararse, con tu voz sonando.
    final deAntes = Microfono.actual;
    Microfono.actual = MicrofonoDeMentira(() => voz(tonoDe(1)))..dura = const Duration(minutes: 1);
    Future<void> Function(WidgetTester) grabarLinea({bool bien = true}) => (t) async {
          for (var i = 0; i < 40 && find.byIcon(Icons.mic_rounded).evaluate().isEmpty; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await t.pump(const Duration(milliseconds: 50));
          }
          // Se oye lo que tocaba; si no, la segunda sílaba y la última suenan a otra cosa.
          final tarjeta = t.widget<TarjetaDecir>(find.byType(TarjetaDecir));
          final linea = tarjeta.dialogo.firstWhere((l) => tarjeta.papel == null || l.quien == tarjeta.papel);
          final dichas = [for (final s in linea.silabas) if (s.isNotEmpty && s != 'r') s];
          if (!bien) dichas[1] = 'sì';
          if (!bien) dichas.last = 'lè';
          oido.loOido = LoOido(sonidos: dichas, escrito: '');
          await t.tap(find.byIcon(Icons.mic_rounded));
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(find.text('Ya la dije: comparar'));
          for (var i = 0; i < 10; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await t.pump(const Duration(milliseconds: 50));
          }
        };
    await capturar(tester, '01h2_paso_decir_comparar', paso(PasoUnidad.decir), accion: grabarLinea());
    await capturar(tester, '01h3_paso_decir_otra', paso(PasoUnidad.decir), accion: grabarLinea(bien: false));
    await capturar(tester, '11c_frases_decir', const PantallaDecirFrases(situacion: Situacion.compras),
        accion: grabarLinea(bien: false));
    Microfono.actual = deAntes;
    final deDos = camino.unidades.firstWhere((u) => u.id == 205);
    PantallaPaso pasoDeDos(PasoUnidad p) => PantallaPaso(unidad: deDos, paso: p);
    await capturar(tester, '01i_unidad_hsk2', PantallaUnidad(unidad: deDos));
    await capturar(tester, '01j_paso_leer', pasoDeDos(PasoUnidad.leer), accion: (t) async {
      await t.tap(find.byType(InkWell).at(1));
      await t.pump(const Duration(milliseconds: 400));
    });
    await capturar(tester, '01k_paso_leer_pregunta', pasoDeDos(PasoUnidad.leer), accion: (t) async {
      await t.tap(find.text('Ya lo leí'));
      await t.pump(const Duration(milliseconds: 400));
    });
    final deCuatro = camino.unidades.firstWhere((u) => u.id == 420);
    PantallaPaso leerDeCuatro() => PantallaPaso(unidad: deCuatro, paso: PasoUnidad.leer);
    final parrafo = (await tester.runAsync(() => repo.contenidoDeUnidad(420)))!.lectura!;
    Future<void> hoja(WidgetTester t, String texto) async {
      await t.enterText(find.byType(TextField), texto);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 400));
    }

    Widget escribir() => FondoTintaChina(
          child: Scaffold(
            appBar: BarraSuperior(titulo: 'Leer', subtitulo: 'Unidad 20 · ${deCuatro.titulo}'),
            body: SafeArea(
              child: TarjetaParrafo(
                  parrafo: parrafo.parrafo!, modelo: parrafo, onGuardar: (_) {}, onSiguiente: () {}),
            ),
          ),
        );
    await capturar(tester, '01s_unidad_hsk4', PantallaUnidad(unidad: deCuatro));
    await capturar(tester, '01t_texto_oido', leerDeCuatro());
    await capturar(tester, '01u_pregunta_oida', leerDeCuatro(), accion: (t) async {
      await t.tap(find.text('Ya lo oí'));
      await t.pump(const Duration(milliseconds: 400));
    });
    await capturar(tester, '01v_parrafo', escribir(), accion: (t) => hoja(t, '我和${parrafo.parrafo!.palabras.first}。'));
    await capturar(tester, '01w_parrafo_modelo', escribir(), accion: (t) async {
      await hoja(t, '我和${parrafo.parrafo!.palabras.first}。');
      await t.tap(find.text('Comparar con un modelo'));
      await t.pump(const Duration(milliseconds: 400));
    });
    await capturar(tester, '01x_unidad_hsk5', PantallaUnidad(unidad: camino.unidades.firstWhere((u) => u.id == 560)));
    await capturar(tester, '01z_unidad_hsk6', PantallaUnidad(unidad: camino.unidades.firstWhere((u) => u.id == 638)));
    await capturar(tester, '01y_otro_nivel', const PantallaInicio(), accion: (t) async {
      await t.tap(find.byTooltip('Ir a otro nivel'));
      await t.pump(const Duration(milliseconds: 400));
    });
    // El final del camino: los temas de HSK 7-9 (uno terminado y otro a medias).
    await tester.runAsync(() async {
      await repo.marcarCapitulo(temas[0].clave, 1);
      await repo.marcarCapitulo(temas[0].clave, 2);
      await repo.marcarCapitulo(temas[2].clave, 1);
    });
    await capturar(tester, '06e_temas_camino', const PantallaInicio(), accion: (t) async {
      await t.tap(find.byTooltip('Ir a otro nivel'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.widgetWithText(PopupMenuItem<int>, tr('HSK 7-9, por temas')));
      await t.pump(const Duration(milliseconds: 600));
    });
    await capturar(tester, '01l_teclado', const PantallaTeclado());
    await capturar(tester, '01m_teclado_mal', const PantallaTeclado(), accion: (t) async {
      await t.enterText(find.byType(TextField), '我们不是');
      await t.pump();
      await t.tap(find.text('Comprobar'));
      await t.pump(const Duration(milliseconds: 400));
    });
    Future<void> hastaPregunta(WidgetTester t, int n) async {
      for (var i = 1; i < n; i++) {
        await t.tap(find.text('No lo sé'));
        await t.pump();
      }
      await t.pump(const Duration(milliseconds: 400));
    }

    await capturar(tester, '01n_examen_texto', const PantallaExamen.simulacro(nivel: 2), accion: (t) => hastaPregunta(t, 45));
    await capturar(tester, '01o_examen_ordenar', const PantallaExamen.simulacro(nivel: 2), accion: (t) => hastaPregunta(t, 51));
    await capturar(tester, '01p_examen_trazar', const PantallaExamen.simulacro(nivel: 2), accion: (t) => hastaPregunta(t, 56));
    await capturar(tester, '01q_examen_resultado', const PantallaExamen.simulacro(nivel: 2), accion: (t) => hastaPregunta(t, 61));
    await capturar(tester, '01r_parte_oral', const PantallaParteOral(nivel: 2));
    await tester.runAsync(() async {
      await base.db.delete('progreso_palabras');
      await base.db.delete('progreso_unidades');
      await terminarCamino(base);
    });
    // Terminado el camino, «Continuar» sigue con lo nuevo de tu nivel: se
    // enseña (una palabra), y luego se pregunta.
    await capturar(tester, '02_sesion', const PantallaSesion());
    await capturar(tester, '02b_sesion_escribir', const PantallaSesion(), accion: (t) => _avanzarHasta(t, TarjetaEscribir));
    await capturar(tester, '02c_sesion_frase', const PantallaSesion(), accion: (t) => _avanzarHasta(t, TarjetaFrase));
    await capturar(tester, '03_niveles', const PantallaSeleccion());
    await capturar(tester, '04_estudio', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)));
    await capturar(tester, '04b_estudio_mas', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)),
        accion: (t) => t.tap(find.text('Más'), warnIfMissed: false));
    // Escrito sin errores (la calificación sugerida) y con el primer trazo
    // dibujado al revés (la pista).
    await capturar(tester, '04c_calificar', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)),
        accion: _escribir);
    await capturar(tester, '04d_al_reves', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)),
        alMomento: true, accion: (t) async {
      await _trazar(t, 0, alReves: true);
      await t.pump(const Duration(milliseconds: 300));
    });
    await capturar(tester, '05_radicales', const PantallaRadicales());
    await capturar(tester, '05b_familia', const PantallaFamiliaRadical(numero: 38));
    await capturar(tester, '06_biblioteca', const PantallaBiblioteca());
    await capturar(tester, '06b_libro', PantallaLibro(libro: libro));
    await capturar(tester, '07_lectura', PantallaLectura(libro: libro, capitulos: capitulos, indice: 0));
    await capturar(tester, '07b_ficha', PantallaLectura(libro: libro, capitulos: capitulos, indice: 0),
        accion: (t) => t.tap(find.text('四').first, warnIfMissed: false));
    await capturar(tester, '07c_preguntas', PantallaLectura(libro: libro, capitulos: capitulos, indice: 0),
        accion: (t) async {
      await t.scrollUntilVisible(find.text('¿Qué entendiste?'), 400, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(ListView), const Offset(0, -420), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 600));
      final opciones = find.descendant(of: find.byType(PreguntasComprension), matching: find.byType(BotonOpcion));
      await t.tap(opciones.at(1), warnIfMissed: false);
      await t.tap(opciones.at(6), warnIfMissed: false);
    });
    await capturar(tester, '06f_guiones', const PantallaGuiones(nivel: 2));
    await capturar(tester, '06g_guion', const PantallaGuiones(nivel: 2), accion: (t) async {
      await t.tap(find.text(guion.titulo));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text(guion.papeles.first.quien));
      await t.pump(const Duration(milliseconds: 400));
    });
    await capturar(tester, '06c_temas', const PantallaTemas());
    await capturar(tester, '06d_tema', PantallaLibro(libro: temas[3]));
    final textos = (await tester.runAsync(() => repo.capitulos(temas[3])))!;
    await capturar(tester, '07d_texto', PantallaLectura(libro: temas[3], capitulos: textos, indice: 0),
        accion: (t) async {
      await t.tap(find.text(tr('Palabras de este texto: {0}', [textos.first.palabras.length])));
      await t.pump(const Duration(milliseconds: 400));
    });
    await capturar(tester, '07e_texto_final', PantallaLectura(libro: temas[3], capitulos: textos, indice: 0),
        accion: (t) async {
      await t.scrollUntilVisible(find.text(tr('Terminé este texto')), 500, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(ListView), const Offset(0, -900), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 600));
    });
    await capturar(tester, '08_estadisticas', const PantallaEstadisticas());
    // Con una versión nueva: se avisa aquí, no en el inicio.
    final conVersionNueva = PantallaAjustes(
      versionNueva: VersionNueva(
        version: '2.1.0-beta.3',
        pagina: Uri.parse('https://github.com/AbraKdabra1/hanzi_dojo/releases'),
        descarga: Uri.parse('https://github.com/descarga/arm64.apk'),
        tamano: 67731702,
        sha256: '0f' * 32,
      ),
    );
    await capturar(tester, '09_ajustes', conVersionNueva);
    // Bajando, sin conexión y pidiendo el permiso (Android es de mentira).
    var lista = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('hanzi_dojo/instalar'),
        (llamada) async => switch (llamada.method) {
              'preparar' => {'ruta': 'app.apk.parte', 'lista': lista},
              'instalar' => 'sinPermiso',
              _ => null,
            });
    Instalador.pausa = Duration.zero;
    Instalador.descargar = (url, destino,
        {required tamano, required control, required avance, espera = Duration.zero}) {
      avance(tamano * 2 ~/ 5);
      return Completer<ResultadoDescarga>().future;
    };
    Future<void> tocar(WidgetTester t, String boton) => t.tap(find.text(boton).first);
    await capturar(tester, '09d_actualizar_bajando', conVersionNueva, accion: (t) async {
      Instalador.unico.reiniciar();
      await t.pump();
      await tocar(t, 'Actualizar');
    });
    Instalador.descargar = (url, destino,
            {required tamano, required control, required avance, espera = Duration.zero}) async =>
        ResultadoDescarga.sinConexion;
    await capturar(tester, '09e_actualizar_falla', conVersionNueva, soloClaro: true, accion: (t) async {
      Instalador.unico.reiniciar();
      await t.pump();
      await tocar(t, 'Actualizar');
    });
    lista = true;
    await capturar(tester, '09f_actualizar_permiso', conVersionNueva, soloClaro: true, accion: (t) async {
      Instalador.unico.reiniciar();
      await t.pump();
      await tocar(t, 'Actualizar');
    });
    Instalador.unico.reiniciar();
    await capturar(tester, '09b_ajustes_versiones', const PantallaAjustes(), accion: (t) async {
      await t.scrollUntilVisible(find.text('Enviar mi opinión'), 300, scrollable: find.byType(Scrollable).first);
    });
    // La voz de Google en un teléfono que no la tiene (el motor es de mentira).
    const canalVoz = MethodChannel('flutter_tts');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canalVoz,
        (l) async => switch (l.method) {
              'getEngines' => ['com.huawei.tts'],
              'getDefaultEngine' => 'com.huawei.tts',
              _ => 1,
            });
    Voz.desactivada = false;
    Voz.elegir(FuenteVoz.google);
    await capturar(tester, '09v_ajustes_voz', const PantallaAjustes(), accion: (t) async {
      await t.scrollUntilVisible(find.text('Ajustes de voz'), 300, scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(t.element(find.text('Voz')));
    });
    Voz.olvidarVozDelTelefono();
    Voz.desactivada = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canalVoz, null);
    await capturar(tester, '09c_resumen_beta', const PantallaResumenBeta(), accion: (t) async {
      await t.enterText(find.byType(TextField), 'El tutorial se entiende muy bien. No sabía dónde estaban los tonos.');
    });
    await capturar(tester, '10_bateria', const PantallaBateria());
    await capturar(tester, '10b_errores', const PantallaErrores());
    await capturar(tester, '11_practica', const PantallaPractica());
    await capturar(tester, '11b_frases', const PantallaFrases());
    await capturar(tester, '12_tonos', const PantallaTonos(nivel: 1),
        accion: (t) => t.tap(find.text('3.º tono'), warnIfMissed: false));
    await capturar(tester, '12b_tonos_palabras', const PantallaTonos(nivel: 2),
        accion: (t) => t.tap(find.text('Palabras'), warnIfMissed: false));
    // «Tu tono» con una voz de mentira: primero se ve sin grabar, luego bien y mal.
    var tonoDicho = 0;
    final mic = MicrofonoDeMentira(() => voz(tonoDe(tonoDicho)));
    Microfono.actual = mic;
    oido.loOido = const LoOido(sonidos: ['zuǎn', 'jī'], escrito: '');
    Future<void> Function(WidgetTester) decir({required bool bien, String? silaba}) => (t) async {
          final s = silaba ?? t.widget<PinyinPorTonos>(find.byType(PinyinPorTonos)).silabas.first;
          final tono = int.parse(s[s.length - 1]);
          tonoDicho = bien ? tono : (tono == 4 ? 2 : 4);
          await t.tap(find.byIcon(Icons.mic_rounded));
          for (var i = 0; i < 20; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
            await t.pump(const Duration(milliseconds: 100));
          }
        };
    await capturar(tester, '12c_tu_tono', const PantallaTuTono(nivel: 1));
    await capturar(tester, '12d_tu_tono_bien', const PantallaTuTono(nivel: 1), accion: decir(bien: true));
    await capturar(tester, '12e_tu_tono_otro', const PantallaTuTono(nivel: 1), accion: decir(bien: false));
    await capturar(tester, '12f_pares', const PantallaPares(contraste: Contraste.zhJ));
    await capturar(tester, '12g_pares_contestada', const PantallaPares(contraste: Contraste.zhJ),
        accion: (t) async => t.tap(find.byType(BotonOpcion).first));
    await capturar(tester, '12h_pares_comparar', const PantallaPares(contraste: Contraste.zhJ), accion: (t) async {
      await t.tap(find.byType(BotonOpcion).first);
      await t.pump(const Duration(milliseconds: 100));
      await t.ensureVisible(find.byIcon(Icons.mic_rounded));
      await t.pump();
      await decir(bien: true, silaba: 'zhi1')(t);
      for (var i = 0; i < 40 && find.text('Oír las dos voces').evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.ensureVisible(find.text('Oír las dos voces'));
    });
    await capturar(tester, '13_escucha', const PantallaEscucha(nivel: 1));
    await capturar(tester, '14_vocabulario', const PantallaVocabulario(nivel: 1), accion: (t) async {
      // Lo nuevo primero se enseña; a las tres tarjetas se pregunta.
      for (var i = 0; i < 8 && find.text('Mostrar').evaluate().isEmpty; i++) {
        await t.tap(find.text('Siguiente'));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.tap(find.text('Mostrar'));
    });
    await capturar(tester, '15_pinyin', const PantallaPinyin(nivel: 1), accion: (t) async {
      await t.enterText(find.byType(TextField), 'ni3hao');
    });
    await capturar(tester, '16_logros', const PantallaLogros());
    // Con algunos ganados, y el aviso de que ganaste uno.
    await tester.runAsync(() async {
      for (final (i, clave) in ['primer_caracter', 'racha_7', 'caracteres_100'].indexed) {
        await base.db.insert('logros', {'clave': clave, 'momento': 1790000000 + i * 86400},
            conflictAlgorithm: ConflictAlgorithm.replace); // quizá ya se ganó en otra captura
      }
    });
    await capturar(tester, '16b_logros_ganados', const PantallaLogros());
    await capturar(tester, '16c_logro_nuevo', const PantallaLogros(), accion: (t) async {
      unawaited(mostrarLogrosNuevos(t.element(find.byType(PantallaLogros)), [Logros.todos[1]]));
    });
    await tester.runAsync(() => base.db.delete('logros'));
    await capturar(
        tester,
        '13b_fin_de_ronda',
        FondoTintaChina(
          child: Scaffold(body: ResumenRonda(aciertos: 8, total: 10, onOtraRonda: () {})),
        ));
    await capturar(tester, '17_compartir', const PantallaCompartir());
    await capturar(tester, '18_simulacro', const PantallaExamen.simulacro(nivel: 1));
    // Los resultados: sin saber ninguna.
    Future<void> sinSaber(WidgetTester t) async {
      for (var i = 0; i < 40 && find.text('No lo sé').evaluate().isNotEmpty; i++) {
        await t.tap(find.text('No lo sé'), warnIfMissed: false);
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    await capturar(tester, '18b_resultado', const PantallaExamen.simulacro(nivel: 1), accion: sinSaber);
    await capturar(tester, '18c_ubicacion', const PantallaExamen.ubicacion(), accion: sinSaber);
    await capturar(tester, '19_buscar_dibujo', const PantallaBuscarDibujo());
    await capturar(tester, '19b_apoyo', const PantallaCreditos(), accion: (t) async {
      await t.scrollUntilVisible(find.text('Apoyar el proyecto'), 300, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Apoyar el proyecto'), warnIfMissed: false);
    });

    // Chino desde cero: la lista y algunos pasos.
    Future<void> avanzar(WidgetTester t, int pasos) async {
      for (var i = 0; i < pasos; i++) {
        await t.tap(find.text('Siguiente'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
      }
    }

    // Eligió empezar desde cero y lleva una.
    await tester.runAsync(() async {
      await base.db.delete('progreso_unidades');
      await repo.elegirDesdeCero(true);
      await repo.terminarLeccion(0);
      await repo.revisarLogros(); // que no salga su aviso encima
    });
    await capturar(tester, '24_desde_cero', const PantallaInicio());
    await capturar(tester, '24b_leccion_origen', const PantallaLeccion(indice: 1), accion: (t) async {
      await avanzar(t, 1);
      await t.tap(find.text('?').first);
    });
    await capturar(tester, '24c_leccion_trazos', const PantallaLeccion(indice: 2));
    await capturar(tester, '24d_leccion_pinyin', const PantallaLeccion(indice: 3), accion: (t) => avanzar(t, 3));
    await capturar(tester, '24e_leccion_tonos', const PantallaLeccion(indice: 4), accion: (t) => avanzar(t, 1));
    await capturar(tester, '24f_leccion_escribir', const PantallaLeccion(indice: 5), accion: (t) => avanzar(t, 1));
    // Terminó las seis: el festejo, y lo que sigue es la primera unidad.
    await tester.runAsync(() async {
      for (var i = 0; i < DesdeCeroRepositorio.totalLecciones; i++) {
        await repo.terminarLeccion(i);
      }
      await repo.cerrarDesdeCero();
    });
    await capturar(tester, '24i_desbloqueado', const _ConFestejo());

    // La interfaz en inglés (Ajustes › Idioma).
    Idioma.actual.value = Lengua.ingles;
    await capturar(tester, '20_inicio_en', const PantallaInicio());
    await capturar(tester, '21_estudio_en', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)));
    await capturar(tester, '22_practica_en', const PantallaPractica());
    await capturar(tester, '23_ajustes_en', const PantallaAjustes());

    // Para las tiendas (AppGallery, F-Droid): sin el aviso de versión nueva,
    // en tema claro y a resolución completa. herramientas/capturas_tienda.py
    // les pone marco y título (fastlane/metadata/android/*/images/).
    await tester.runAsync(() => repo.guardarAvisarVersiones(false));
    for (final (sufijo, lengua) in [('es', Lengua.espanol), ('en', Lengua.ingles)]) {
      Idioma.actual.value = lengua;
      Future<void> tienda(String nombre, Widget pantalla, {Future<void> Function(WidgetTester)? accion}) =>
          capturar(tester, 'tienda_${sufijo}_$nombre', pantalla, accion: accion, escala: 3, soloClaro: true);
      await tienda('1_inicio', const PantallaInicio());
      await tienda('2_estudio', PantallaEstudio(filtro: FiltroEstudio.unico(idHao)));
      await tienda('3_tonos', const PantallaTonos(nivel: 1));
      await tienda('4_lectura', PantallaLectura(libro: libro, capitulos: capitulos, indice: 0));
      await tienda('5_desde_cero', const PantallaLeccion(indice: 3), accion: (t) async {
        for (var i = 0; i < 3; i++) {
          await t.tap(find.text(tr('Siguiente')));
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
        }
      });
      await tienda('6_practica', const PantallaPractica());
    }
    Idioma.actual.value = Lengua.espanol;
  }, skip: !_pedidas);
}

/// El inicio con el festejo de haber terminado las lecciones encima (en la app
/// sale una sola vez; aquí, en cada vuelta de la captura).
class _ConFestejo extends StatefulWidget {
  const _ConFestejo();

  @override
  State<_ConFestejo> createState() => _ConFestejoState();
}

class _ConFestejoState extends State<_ConFestejo> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => festejarDesdeCero(context));
  }

  @override
  Widget build(BuildContext context) => const PantallaInicio();
}
