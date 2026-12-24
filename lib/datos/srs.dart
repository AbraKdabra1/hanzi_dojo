// ─────────────────────────────────────────────────────────────────────────────
// srs.dart — Cuándo toca volver a ver algo (FSRS-6)
//
// Idea: cada vez que practicas algo lo calificas. Con eso la app estima dos
// números de tu memoria y calcula cuándo estás por olvidarlo:
//   · estabilidad: días que tardas en bajar a 90 % de probabilidad de
//     recordarlo. Crece con cada acierto, más cuanto más cerca estabas de
//     olvidarlo.
//   · dificultad: de 1 (fácil) a 10 (difícil).
// El siguiente repaso cae el día en que la probabilidad llega a [Fsrs.retencion].
//
// FSRS (Free Spaced Repetition Scheduler) es de Jarrett Ye y Open Spaced
// Repetition. Aquí van sus fórmulas y sus valores por defecto de la versión 6,
// comprobados con los casos de prueba de py-fsrs (test/srs_test.dart). Hasta
// la 2.2 la app usaba SM-2; ver repaso.dart para el cambio.
//
// Todo aquí es cálculo puro (sin base de datos) para poder probarlo.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import '../idioma.dart';
import 'modelos.dart' show Progreso;

/// Botones que ves al terminar una tarjeta.
enum Calificacion {
  dificil(0, 1, 'Difícil'),
  medio(3, 3, 'Medio'),
  facil(5, 4, 'Fácil');

  const Calificacion(this.q, this.grado, this._etiqueta);

  /// Como se guarda en el historial (0, 3 o 5: la escala de SM-2, para que los
  /// repasos de antes y los de ahora se lean igual).
  final int q;

  /// Como la usa FSRS: 1 no lo recordé, 3 lo recordé, 4 fue muy fácil.
  final int grado;
  final String _etiqueta;

  /// Nombre del botón en el idioma de la interfaz.
  String get etiqueta => tr(_etiqueta);

  /// true si cuenta como "lo recordé".
  bool get aprobado => q >= 3;

  /// Calificación sugerida al escribir un carácter de [trazos] trazos.
  ///
  /// Con la silueta a la vista nunca es "Fácil": copiar no demuestra que lo
  /// recuerdes. De memoria, "Fácil" pide cero errores y además soltura.
  static Calificacion sugerida(
    int errores, {
    int trazos = 0,
    Duration duracion = Duration.zero,
    bool conSilueta = false,
  }) {
    if (errores > 2) return dificil;
    if (errores > 0 || conSilueta) return medio;
    final suelto = Duration(milliseconds: 4000 + 1500 * trazos);
    return duracion <= suelto ? facil : medio;
  }
}

/// Lo que FSRS sabe de tu memoria de una cosa.
class Memoria {
  const Memoria(this.estabilidad, this.dificultad);

  final double estabilidad;
  final double dificultad;

  @override
  String toString() => 'Memoria(S: $estabilidad, D: $dificultad)';
}

/// Las fórmulas de FSRS-6, con sus valores por defecto.
abstract final class Fsrs {
  /// Los 21 parámetros por defecto de FSRS-6.
  static const pesos = [
    0.212, 1.2931, 2.3065, 8.2956, 6.4133, 0.8334, 3.0194, //
    0.001, 1.8722, 0.1666, 0.796, 1.4835, 0.0614, 0.2629, //
    1.6483, 0.6014, 1.8729, 0.5425, 0.0912, 0.0658, 0.1542,
  ];

  /// Con qué probabilidad de recordarlo toca repasar.
  static const retencion = 0.9;

  static const estabilidadMinima = 0.001;

  /// Ningún repaso se aleja más de esto (diez años).
  static const intervaloMaximo = 3650;

  static final double _caida = -pesos[20];
  static final double _factor = math.pow(0.9, 1 / _caida) - 1;

  /// Probabilidad de recordar algo de estabilidad [s] tras [dias] días.
  static double recuerdo(num dias, double s) =>
      math.pow(1 + _factor * math.max(0, dias) / s, _caida).toDouble();

  /// Días hasta que la probabilidad baja a [retencion].
  static int intervalo(double s) =>
      (s / _factor * (math.pow(retencion, 1 / _caida) - 1)).round().clamp(1, intervaloMaximo);

  static double _acotar(double s) => math.max(s, estabilidadMinima);

  static double _dificultadInicial(int grado) => pesos[4] - math.exp(pesos[5] * (grado - 1)) + 1;

  /// La primera vez que contestas.
  static Memoria primera(int grado) =>
      Memoria(_acotar(pesos[grado - 1]), _dificultadInicial(grado).clamp(1, 10).toDouble());

  /// Después de contestar otra vez, [dias] días (de calendario) después.
  static Memoria siguiente(Memoria m, int grado, int dias) {
    final double s;
    if (dias < 1) {
      s = _mismoDia(m.estabilidad, grado);
    } else {
      final r = recuerdo(dias, m.estabilidad);
      s = grado == 1 ? _trasOlvidar(m, r) : _trasRecordar(m, r, grado);
    }
    return Memoria(_acotar(s), _dificultad(m.dificultad, grado));
  }

  static double _dificultad(double d, int grado) {
    final cambio = -pesos[6] * (grado - 3);
    final conFreno = d + (10 - d) / 9 * cambio;
    return (pesos[7] * _dificultadInicial(4) + (1 - pesos[7]) * conFreno).clamp(1, 10).toDouble();
  }

  static double _trasRecordar(Memoria m, double r, int grado) =>
      m.estabilidad *
      (1 +
          math.exp(pesos[8]) *
              (11 - m.dificultad) *
              math.pow(m.estabilidad, -pesos[9]) *
              (math.exp((1 - r) * pesos[10]) - 1) *
              (grado == 2 ? pesos[15] : 1) *
              (grado == 4 ? pesos[16] : 1));

  static double _trasOlvidar(Memoria m, double r) => math.min(
        pesos[11] *
            math.pow(m.dificultad, -pesos[12]) *
            (math.pow(m.estabilidad + 1, pesos[13]) - 1) *
            math.exp((1 - r) * pesos[14]),
        m.estabilidad / math.exp(pesos[17] * pesos[18]),
      );

  static double _mismoDia(double s, int grado) {
    final aumento = math.exp(pesos[17] * (grado - 3 + pesos[18])) * math.pow(s, -pesos[19]);
    return s * (grado >= 2 ? math.max(aumento, 1.0) : aumento);
  }

  /// La memoria que corresponde a un estado de SM-2 (cuando no hay historial
  /// con qué calcularla): se da por hecho que SM-2 acertaba con 90 %.
  static Memoria desdeSm2({required int intervaloDias, required double factor}) {
    final s = math.max(intervaloDias, 1).toDouble();
    final d = 11 - (factor - 1) / (math.exp(pesos[8]) * math.pow(s, -pesos[9]) * (math.exp(0.1 * pesos[10]) - 1));
    return Memoria(s, d.clamp(1, 10).toDouble());
  }
}

/// Días de calendario entre dos momentos (hora local): de las 23:00 a las 8:00
/// del día siguiente es 1.
int diasEntre(DateTime desde, DateTime hasta) =>
    DateTime.utc(hasta.year, hasta.month, hasta.day).difference(DateTime.utc(desde.year, desde.month, desde.day)).inDays;

/// Estado de repaso de un carácter, una palabra o una frase.
class EstadoSrs {
  const EstadoSrs({this.intervaloDias = 0, this.aciertosSeguidos = 0, this.memoria, this.ultimaVez});

  /// El de [p]; vacío si nunca lo has practicado.
  EstadoSrs.de(Progreso? p)
      : this(
          intervaloDias: p?.intervaloDias ?? 0,
          aciertosSeguidos: p?.aciertosSeguidos ?? 0,
          memoria: p?.memoria,
          ultimaVez: p?.ultimaVez,
        );

  final int intervaloDias;
  final int aciertosSeguidos;

  /// null si aún no hay ningún repaso.
  final Memoria? memoria;
  final DateTime? ultimaVez;

  /// Aplica una calificación y devuelve el nuevo estado.
  EstadoSrs calificar(Calificacion c, DateTime ahora) {
    final anterior = memoria;
    final nueva = anterior == null
        ? Fsrs.primera(c.grado)
        : Fsrs.siguiente(anterior, c.grado, ultimaVez == null ? 0 : math.max(0, diasEntre(ultimaVez!, ahora)));
    return EstadoSrs(
      // Lo que no recordaste vuelve mañana pase lo que pase (y además en unos
      // minutos: ver sesion_estudio.dart).
      intervaloDias: c.aprobado ? Fsrs.intervalo(nueva.estabilidad) : 1,
      aciertosSeguidos: c.aprobado ? aciertosSeguidos + 1 : 0,
      memoria: nueva,
      ultimaVez: ahora,
    );
  }

  /// Fecha del próximo repaso a partir de [ahora]: el INICIO (00:00, hora
  /// local) del día que toca. Así un carácter con intervalo de 1 día que
  /// practicaste a las 21:00 ya está listo desde temprano al día siguiente,
  /// no hasta las 21:00. (DateTime acomoda solo "día 32" al mes siguiente.)
  DateTime proximoRepaso(DateTime ahora) =>
      DateTime(ahora.year, ahora.month, ahora.day + intervaloDias);
}

/// "mañana", "en 6 días"… cuándo vuelve algo con [progreso] si lo calificas
/// con [c].
String cuandoVuelve(Progreso? progreso, Calificacion c, DateTime ahora) {
  if (!c.aprobado) return tr('otra vez hoy');
  final d = EstadoSrs.de(progreso).calificar(c, ahora).intervaloDias;
  if (d <= 1) return tr('mañana');
  if (d < 30) return tr('en {0} días', [d]);
  final meses = (d / 30).round();
  if (meses < 24) return meses <= 1 ? tr('en un mes') : tr('en {0} meses', [meses]);
  return tr('en {0} años', [(d / 365).round()]);
}
