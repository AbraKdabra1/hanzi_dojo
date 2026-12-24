// ─────────────────────────────────────────────────────────────────────────────
// tema.dart — Colores de la app: modo claro (papel de arroz) y modo oscuro
// («tinta»)
//
// ¿Por qué un modo oscuro? En pantallas OLED (como la del Huawei Pura 70)
// cada píxel negro está APAGADO: una pantalla oscura gasta bastante menos
// batería que una clara, sobre todo en sesiones largas de práctica.
//
// Las pantallas no usan colores fijos (Colors.black87, grey.shade600…) sino
// los de ColoresTinta, que cambian con el modo:
//     final c = context.colores;   Text('Hola', style: TextStyle(color: c.tinta))
//
// Regla de color: tinta y papel, con UN acento (rojo ciruelo) que marca solo
// lo que sigue: el renglón que toca, la calificación sugerida, hoy en el
// calendario, el trazo que va. Verde y rojo (bien, mal) quedan para las
// respuestas, y los colores del pinyin para los tonos (pinyin_helper.dart).
// Fuera de aquí no hay colores sueltos: lo revisa test/calma_test.dart.
//
// Apariencia (Ajustes): Automática (la del teléfono), Clara u Oscura.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'simbolos_web.dart';

@immutable
class ColoresTinta extends ThemeExtension<ColoresTinta> {
  const ColoresTinta({
    required this.oscuro,
    required this.papelArriba,
    required this.papelAbajo,
    required this.mancha,
    required this.tinta,
    required this.suave,
    required this.tenue,
    required this.icono,
    required this.tarjeta,
    required this.bordeTarjeta,
    required this.sombra,
    required this.translucido,
    required this.separador,
    required this.hoja,
    required this.boton,
    required this.textoBoton,
    required this.lienzo,
    required this.bordeLienzo,
    required this.cuadricula,
    required this.silueta,
    required this.trazo,
    required this.acento,
    required this.textoAcento,
    required this.bien,
    required this.mal,
    required this.burbuja,
    required this.bordeBurbuja,
    required this.cristal,
    required this.cristalOpaco,
    required this.brilloCristal,
    required this.sombraCristal,
    required this.rampa,
  });

  /// true en modo oscuro (para dibujos con variante nocturna: rama, lienzo).
  final bool oscuro;

  /// Degradado del fondo de papel.
  final Color papelArriba, papelAbajo;

  /// Color de las manchas difusas del fondo (sin transparencia; se aplica aparte).
  final Color mancha;

  /// Texto principal, secundario y terciario.
  final Color tinta, suave, tenue;

  /// Íconos neutros.
  final Color icono;

  /// Tarjetas translúcidas (TarjetaVidrio) y su borde y sombra.
  final Color tarjeta, bordeTarjeta, sombra;

  /// Fondos translúcidos pequeños (resumen, buscador, botones claros).
  final Color translucido;

  /// Pistas de barras de avance, divisores suaves.
  final Color separador;

  /// Hojas que suben desde abajo (ficha de carácter) y diálogos propios.
  final Color hoja;

  /// Botón principal ("Estudiar") y su texto.
  final Color boton, textoBoton;

  /// Lienzo de escritura.
  final Color lienzo, bordeLienzo, cuadricula, silueta, trazo;

  /// El único acento: marca lo que sigue. Y el texto que va encima de él.
  final Color acento, textoAcento;

  /// Respuesta correcta e incorrecta.
  final Color bien, mal;

  /// El círculo de los símbolos (widgets/simbolo.dart) y su borde.
  final Color burbuja, bordeBurbuja;

  /// PanelCristal: el degradado con desenfoque y sin él (ahorro de batería),
  /// el brillo de la orilla y la sombra.
  final List<Color> cristal, cristalOpaco;
  final Color brilloCristal, sombraCristal;

  /// Tinta de poco a mucho, para el calendario (el primero es «sin nada»).
  final List<Color> rampa;

  /// Lo que ya estudiaste (celdas de radicales y caracteres).
  Color get visto => Color.alphaBlend(separador, tarjeta);

  /// La línea que enseña el trazo correcto, sobre la pista roja: en tinta,
  /// para que se distinga de ella.
  Color get guia => tinta;

  /// En los libros: el carácter que tocaste y lo que está sonando.
  Color get marcado => tinta.withValues(alpha: 0.16);
  Color get sonando => acento.withValues(alpha: oscuro ? 0.28 : 0.16);

  static const claro = ColoresTinta(
    oscuro: false,
    papelArriba: Color(0xFFF8F4EE),
    papelAbajo: Color(0xFFF2EDE5),
    mancha: Color(0xFF3C2814),
    tinta: Color(0xDE000000),
    suave: Color(0xFF616161),
    tenue: Color(0xFF757575),
    icono: Color(0x8A000000),
    tarjeta: Color(0xB3FFFFFF),
    bordeTarjeta: Color(0xCCFFFFFF),
    sombra: Color(0x14000000),
    translucido: Color(0x99FFFFFF),
    separador: Color(0x14000000),
    hoja: Color(0xFAFFFFFF),
    boton: Color(0xDE000000),
    textoBoton: Colors.white,
    lienzo: Colors.white,
    bordeLienzo: Color(0xFFE0E0E0),
    cuadricula: Color(0xFFE0E0E0),
    silueta: Color(0x1F9E9E9E),
    trazo: Color(0xFF111111),
    acento: Color(0xFF9E1F3D),
    textoAcento: Colors.white,
    bien: Color(0xFF2E7D32),
    mal: Color(0xFFC62828),
    burbuja: Color(0x99FFFFFF),
    bordeBurbuja: Color(0x1A000000),
    cristal: [Color(0xA6FFFFFF), Color(0x59FFFFFF)],
    cristalOpaco: [Color(0xD9FFFFFF), Color(0xBFFFFFFF)],
    brilloCristal: Color(0xE6FFFFFF),
    sombraCristal: Color(0x12000000),
    rampa: [Color(0x12000000), Color(0xFFD6CEC4), Color(0xFFA89D91), Color(0xFF6F655B), Color(0xFF2B2520)],
  );

  /// Noche de tinta: fondos casi negros y cálidos (en OLED, casi apagados),
  /// texto color papel.
  static const oscuroTinta = ColoresTinta(
    oscuro: true,
    papelArriba: Color(0xFF151311),
    papelAbajo: Color(0xFF0E0D0B),
    mancha: Color(0xFFFFE2BE),
    tinta: Color(0xFFEDE6DB),
    suave: Color(0xFFBDB4A8),
    tenue: Color(0xFF948B80),
    icono: Color(0xFFBDB4A8),
    tarjeta: Color(0xCC1F1C19),
    bordeTarjeta: Color(0x1FFFFFFF),
    sombra: Color(0x66000000),
    translucido: Color(0x26FFFFFF),
    separador: Color(0x1FFFFFFF),
    hoja: Color(0xFA1E1B18),
    boton: Color(0xFFEDE6DB),
    textoBoton: Color(0xFF151311),
    lienzo: Color(0xFF1C1916),
    bordeLienzo: Color(0xFF3A342E),
    cuadricula: Color(0xFF3A342E),
    silueta: Color(0x24FFFFFF),
    trazo: Color(0xFFF2ECE2),
    acento: Color(0xFFFF8BA3),
    textoAcento: Color(0xFF2B0A13),
    bien: Color(0xFF81C784),
    mal: Color(0xFFE57373),
    burbuja: Color(0x1AFFFFFF),
    bordeBurbuja: Color(0x1FFFFFFF),
    cristal: [Color(0x33FFFFFF), Color(0x14FFFFFF)],
    cristalOpaco: [Color(0xD92A2622), Color(0xCC1F1C19)],
    brilloCristal: Color(0x2EFFFFFF),
    sombraCristal: Color(0x59000000),
    rampa: [Color(0x1AFFFFFF), Color(0xFF4A433B), Color(0xFF7A7065), Color(0xFFB0A598), Color(0xFFEDE6DB)],
  );

  @override
  ColoresTinta copyWith() => this;

  @override
  ColoresTinta lerp(ThemeExtension<ColoresTinta>? otro, double t) {
    if (otro is! ColoresTinta) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> cs(List<Color> a, List<Color> b) => [for (var i = 0; i < a.length; i++) c(a[i], b[i])];
    return ColoresTinta(
      oscuro: t < 0.5 ? oscuro : otro.oscuro,
      papelArriba: c(papelArriba, otro.papelArriba),
      papelAbajo: c(papelAbajo, otro.papelAbajo),
      mancha: c(mancha, otro.mancha),
      tinta: c(tinta, otro.tinta),
      suave: c(suave, otro.suave),
      tenue: c(tenue, otro.tenue),
      icono: c(icono, otro.icono),
      tarjeta: c(tarjeta, otro.tarjeta),
      bordeTarjeta: c(bordeTarjeta, otro.bordeTarjeta),
      sombra: c(sombra, otro.sombra),
      translucido: c(translucido, otro.translucido),
      separador: c(separador, otro.separador),
      hoja: c(hoja, otro.hoja),
      boton: c(boton, otro.boton),
      textoBoton: c(textoBoton, otro.textoBoton),
      lienzo: c(lienzo, otro.lienzo),
      bordeLienzo: c(bordeLienzo, otro.bordeLienzo),
      cuadricula: c(cuadricula, otro.cuadricula),
      silueta: c(silueta, otro.silueta),
      trazo: c(trazo, otro.trazo),
      acento: c(acento, otro.acento),
      textoAcento: c(textoAcento, otro.textoAcento),
      bien: c(bien, otro.bien),
      mal: c(mal, otro.mal),
      burbuja: c(burbuja, otro.burbuja),
      bordeBurbuja: c(bordeBurbuja, otro.bordeBurbuja),
      cristal: cs(cristal, otro.cristal),
      cristalOpaco: cs(cristalOpaco, otro.cristalOpaco),
      brilloCristal: c(brilloCristal, otro.brilloCristal),
      sombraCristal: c(sombraCristal, otro.sombraCristal),
      rampa: cs(rampa, otro.rampa),
    );
  }
}

extension ColoresDelTema on BuildContext {
  /// Colores del modo actual (claro u oscuro).
  ColoresTinta get colores => Theme.of(this).extension<ColoresTinta>() ?? ColoresTinta.claro;
}

/// Tema visual de toda la app, en claro u oscuro.
ThemeData temaHanziDojo([Brightness brillo = Brightness.light]) {
  final oscuro = brillo == Brightness.dark;
  final c = oscuro ? ColoresTinta.oscuroTinta : ColoresTinta.claro;
  final hoja = c.hoja.withValues(alpha: 1);
  return ThemeData(
    fontFamily: 'NotoSansSC',
    // Versión web: los emoji y símbolos viajan con la app (ver simbolos_web.dart).
    fontFamilyFallback: kIsWeb ? familiasSimbolosWeb : null,
    // En grises y con la tinta como color principal: interruptores, cursores y
    // campos de texto van en tinta. (Material sacaría de la semilla un rosa
    // que competiría con el acento.)
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.black,
      brightness: brillo,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      surface: hoja,
      onSurface: c.tinta,
      primary: Color.alphaBlend(c.boton, c.papelArriba),
      onPrimary: c.textoBoton,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: c.tinta,
      // Íconos de la barra de estado legibles sobre el fondo.
      systemOverlayStyle: oscuro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    dividerColor: c.separador,
    // Los diálogos y las hojas que suben, del mismo papel.
    dialogTheme: DialogThemeData(backgroundColor: hoja, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: hoja,
      modalBackgroundColor: hoja,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: c.tenue.withValues(alpha: 0.5),
    ),
    // Botones principales en tinta (negro de día, papel de noche), como el
    // botón «Estudiar» del inicio; sin el rosa que daría el color semilla.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.boton,
        foregroundColor: c.textoBoton,
        disabledBackgroundColor: c.separador,
        disabledForegroundColor: c.tenue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.tinta,
        side: BorderSide(color: c.tinta.withValues(alpha: 0.6)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.suave)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: c.boton,
        selectedForegroundColor: c.textoBoton,
        foregroundColor: c.tinta,
        side: BorderSide(color: c.bordeLienzo),
      ),
    ),
  );
}

/// Apariencia elegida en Ajustes (la app la escucha para cambiar al momento).
class Apariencia {
  Apariencia._();

  static final modo = ValueNotifier<ThemeMode>(ThemeMode.system);

  /// 'auto' | 'claro' | 'oscuro' (como se guarda en la base).
  static ThemeMode desdeTexto(String? texto) => switch (texto) {
        'claro' => ThemeMode.light,
        'oscuro' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static String aTexto(ThemeMode modo) => switch (modo) {
        ThemeMode.light => 'claro',
        ThemeMode.dark => 'oscuro',
        ThemeMode.system => 'auto',
      };
}
