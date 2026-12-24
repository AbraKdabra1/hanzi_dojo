// Pruebas del calendario de repasos (FSRS-6).
//   flutter test test/srs_test.dart
//
// Los casos con «py-fsrs» son los de la implementación de referencia
// (open-spaced-repetition/py-fsrs, tests/test_basic.py): si pasan, las
// fórmulas son las mismas.

import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/repaso.dart';
import 'package:hanzi_dojo/datos/srs.dart';

void main() {
  group('FSRS-6', () {
    test('py-fsrs test_memo_state: estabilidad y dificultad', () {
      // Otra vez y luego cinco veces Bien, con estos días entre una y otra.
      const dias = [0, 0, 1, 3, 8, 21];
      const grados = [1, 3, 3, 3, 3, 3];
      var m = Fsrs.primera(grados.first);
      for (var i = 1; i < grados.length; i++) {
        m = Fsrs.siguiente(m, grados[i], dias[i]);
      }
      expect(m.estabilidad, closeTo(53.62691, 1e-4));
      expect(m.dificultad, closeTo(6.3574867, 1e-4));
    });

    test('py-fsrs test_review_card: los intervalos', () {
      // Bien dos veces el mismo día y luego cada vez que toca: 2, 11, 46, 163
      // y 498 días. Dos olvidos (con repaso el mismo día) y a empezar casi de
      // nuevo: 2, 4, 7, 12, 21.
      var m = Fsrs.siguiente(Fsrs.primera(3), 3, 0);
      final intervalos = [Fsrs.intervalo(m.estabilidad)];
      for (var i = 0; i < 4; i++) {
        m = Fsrs.siguiente(m, 3, intervalos.last);
        intervalos.add(Fsrs.intervalo(m.estabilidad));
      }
      expect(intervalos, [2, 11, 46, 163, 498]);

      m = Fsrs.siguiente(Fsrs.siguiente(m, 1, 498), 1, 0);
      m = Fsrs.siguiente(m, 3, 0);
      final despues = [Fsrs.intervalo(m.estabilidad)];
      for (var i = 0; i < 4; i++) {
        m = Fsrs.siguiente(m, 3, despues.last);
        despues.add(Fsrs.intervalo(m.estabilidad));
      }
      expect(despues, [2, 4, 7, 12, 21]);
    });

    test('py-fsrs: diez veces Fácil el mismo día baja la dificultad al mínimo', () {
      var m = Fsrs.primera(4);
      for (var i = 0; i < 9; i++) {
        m = Fsrs.siguiente(m, 4, 0);
      }
      expect(m.dificultad, 1);
    });

    test('py-fsrs: la estabilidad nunca baja del mínimo', () {
      var m = Fsrs.primera(1);
      for (var i = 0; i < 1000; i++) {
        m = Fsrs.siguiente(m, 1, i.isEven ? 1 : 0);
        expect(m.estabilidad, greaterThanOrEqualTo(Fsrs.estabilidadMinima));
      }
    });

    test('la estabilidad son los días hasta 90 % de recuerdo', () {
      expect(Fsrs.recuerdo(0, 12), 1);
      expect(Fsrs.recuerdo(12, 12), closeTo(0.9, 1e-9));
      expect(Fsrs.recuerdo(30, 12), lessThan(0.9));
      expect(Fsrs.intervalo(12), 12);
      expect(Fsrs.intervalo(1e9), Fsrs.intervaloMaximo);
    });
  });

  group('EstadoSrs', () {
    final lunes = DateTime(2026, 3, 9, 21);

    test('la primera vez: Difícil mañana, Medio en 2 días y Fácil en 8', () {
      int dias(Calificacion c) => const EstadoSrs().calificar(c, lunes).intervaloDias;
      expect([for (final c in Calificacion.values) dias(c)], [1, 2, 8]);
    });

    test('Difícil vuelve mañana y reinicia la racha, pero no borra lo aprendido', () {
      final maduro = EstadoSrs(
          intervaloDias: 60, aciertosSeguidos: 5, memoria: const Memoria(60, 5), ultimaVez: DateTime(2026, 1, 8));
      final e = maduro.calificar(Calificacion.dificil, lunes);
      expect(e.intervaloDias, 1);
      expect(e.aciertosSeguidos, 0);
      expect(e.memoria!.estabilidad, inExclusiveRange(1, 60));
      // Al recordarlo en la misma sesión ya no espera solo un día.
      expect(e.calificar(Calificacion.medio, lunes.add(const Duration(minutes: 5))).intervaloDias, greaterThan(2));
    });

    test('cuenta días de calendario: de la noche a la mañana es un día', () {
      expect(diasEntre(lunes, DateTime(2026, 3, 10, 7)), 1);
      expect(diasEntre(lunes, DateTime(2026, 3, 9, 23, 59)), 0);
      expect(diasEntre(DateTime(2026, 2, 28), DateTime(2026, 3, 1)), 1);
    });

    test('recordarlo cuando ya casi lo olvidabas lo aleja más', () {
      final e = EstadoSrs(intervaloDias: 10, aciertosSeguidos: 2, memoria: const Memoria(10, 5), ultimaVez: lunes);
      final aTiempo = e.calificar(Calificacion.medio, lunes.add(const Duration(days: 10)));
      final antes = e.calificar(Calificacion.medio, lunes.add(const Duration(days: 2)));
      expect(aTiempo.intervaloDias, greaterThan(antes.intervaloDias));
    });

    test('el repaso vence al INICIO del día que toca', () {
      const unDia = EstadoSrs(intervaloDias: 1);
      expect(unDia.proximoRepaso(DateTime(2026, 3, 9, 21, 15)), DateTime(2026, 3, 10));
      const seisDias = EstadoSrs(intervaloDias: 6);
      expect(seisDias.proximoRepaso(DateTime(2026, 2, 27, 8)), DateTime(2026, 3, 5));
    });
  });

  group('Calificación sugerida', () {
    test('según los errores y la soltura', () {
      const rapido = Duration(seconds: 8), lento = Duration(seconds: 40);
      expect(Calificacion.sugerida(0, trazos: 6, duracion: rapido), Calificacion.facil);
      expect(Calificacion.sugerida(0, trazos: 6, duracion: lento), Calificacion.medio);
      expect(Calificacion.sugerida(2, trazos: 6, duracion: rapido), Calificacion.medio);
      expect(Calificacion.sugerida(5, trazos: 6, duracion: rapido), Calificacion.dificil);
    });

    test('copiar sobre la silueta nunca es Fácil', () {
      expect(Calificacion.sugerida(0, trazos: 6, conSilueta: true), Calificacion.medio);
    });
  });

  group('de SM-2 a FSRS', () {
    test('sin historial: sale del intervalo y el factor', () {
      final normal = Fsrs.desdeSm2(intervaloDias: 30, factor: 2.5);
      expect(normal.estabilidad, 30);
      expect(normal.dificultad, inInclusiveRange(1, 10));
      // Un factor bajo era algo que costaba: más dificultad.
      expect(Fsrs.desdeSm2(intervaloDias: 30, factor: 1.3).dificultad, greaterThan(normal.dificultad));
      expect(Fsrs.desdeSm2(intervaloDias: 0, factor: 2.5).estabilidad, 1);
    });

    test('con historial: se repasa entero, en orden', () {
      final d = DateTime(2026, 5, 1, 20);
      final m = memoriaDeHistorial([
        (d, 1),
        (d.add(const Duration(minutes: 5)), 3),
        (d.add(const Duration(days: 1)), 3),
        (d.add(const Duration(days: 4)), 3),
        (d.add(const Duration(days: 12)), 3),
        (d.add(const Duration(days: 33)), 3),
      ]);
      expect(m.estabilidad, closeTo(53.62691, 1e-4)); // el caso de py-fsrs
    });

    test('los "Fácil" que la app sugería sola valen como "bien"', () {
      expect(TablaRepaso.caracteres.gradoAnterior(5), 3);
      expect(TablaRepaso.caracteres.gradoAnterior(3), 2);
      expect(TablaRepaso.palabras.gradoAnterior(5), 4);
      expect(TablaRepaso.frases.gradoAnterior(0), 1);
    });
  });
}
