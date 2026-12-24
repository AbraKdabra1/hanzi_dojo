// «Continuar»: qué entra en el día, cómo se mezcla y cómo avanza la ronda; y
// en pantalla, una ronda de verdad de principio a fin.
//   flutter test test/sesion_diaria_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_dojo/datos/base_datos.dart';
import 'package:hanzi_dojo/datos/datos_app.dart';
import 'package:hanzi_dojo/datos/repositorio.dart';
import 'package:hanzi_dojo/datos/repositorio_diario.dart';
import 'package:hanzi_dojo/datos/repositorio_frases.dart';
import 'package:hanzi_dojo/datos/repositorio_habito.dart';
import 'package:hanzi_dojo/datos/repositorio_practica.dart';
import 'package:hanzi_dojo/datos/sesion_diaria.dart';
import 'package:hanzi_dojo/datos/srs.dart';
import 'package:hanzi_dojo/helpers/sensaciones.dart';
import 'package:hanzi_dojo/screens/pantalla_sesion.dart';
import 'package:hanzi_dojo/widgets/boton_voz.dart';
import 'package:hanzi_dojo/widgets/ejercicio.dart';
import 'package:hanzi_dojo/widgets/lienzo_escritura.dart';
import 'package:hanzi_dojo/widgets/tarjeta_escribir.dart';
import 'package:hanzi_dojo/widgets/tarjeta_frase.dart';
import 'package:hanzi_dojo/widgets/tarjeta_palabra.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ayudas.dart';

Future<ByteData> _leerContenido() async =>
    ByteData.sublistView(await File('assets/db/contenido.db').readAsBytes());

Elemento _p(int id) => Elemento(Habilidad.reconocer, id);
Elemento _c(int id) => Elemento(Habilidad.escribir, id);

void main() {
  group('la cola', () {
    test('intercalar reparte parejo y respeta el orden de cada lista', () {
      expect(intercalar([['a1', 'a2', 'a3', 'a4', 'a5', 'a6'], ['b1', 'b2']]),
          ['a1', 'a2', 'b1', 'a3', 'a4', 'b2', 'a5', 'a6']);
      expect(intercalar<int>([[], [1], []]), [1]);
      expect(intercalar<int>([]), isEmpty);
    });

    test('lo nuevo se enseña y tres tarjetas después se pregunta', () {
      final s = SesionDiaria(PlanDiario(repasos: [for (var i = 1; i <= 5; i++) _p(i)], nuevos: [_c(9)]));
      final orden = <String>[];
      while (s.actual != null) {
        final t = s.actual!;
        orden.add('$t${t.recienVisto ? '?' : ''}');
        t.conocer ? s.conocido() : s.contestada(Calificacion.medio, eraNuevo: t.recienVisto);
      }
      final i = orden.indexOf('+escribir:9');
      expect(orden.indexOf('escribir:9?'), i + 4 > orden.length - 1 ? orden.length - 1 : i + 4);
      expect((s.nuevos, s.repasados), (1, 5));
      expect(s.avance, 1);
    });

    test('lo difícil vuelve; el avance nunca pasa de 1 y termina en 1', () {
      final s = SesionDiaria(PlanDiario(repasos: [for (var i = 1; i <= 6; i++) _p(i)], nuevos: const []));
      final vistos = <int>[];
      while (s.actual != null) {
        vistos.add(s.actual!.elemento.id);
        expect(s.avance, inInclusiveRange(0, 1));
        s.contestada(vistos.length == 1 ? Calificacion.dificil : Calificacion.facil, eraNuevo: false);
      }
      expect(vistos, [1, 2, 3, 4, 1, 5, 6]);
      expect(s.avance, 1);
    });

    test('una ronda no pasa de su tamaño y lleva de todo', () {
      final s = SesionDiaria(PlanDiario(
        repasos: [for (var i = 0; i < 80; i++) i.isEven ? _p(i) : _c(i)],
        nuevos: [for (var i = 100; i < 110; i++) _p(i)],
      ));
      var tarjetas = 0;
      final habilidades = <Habilidad>{};
      var nuevas = 0;
      while (s.actual != null) {
        final t = s.actual!;
        tarjetas++;
        habilidades.add(t.elemento.habilidad);
        if (t.conocer) nuevas++;
        t.conocer ? s.conocido() : s.contestada(Calificacion.medio, eraNuevo: false);
      }
      expect(tarjetas, inInclusiveRange(SesionDiaria.tarjetasPorRonda - 1, SesionDiaria.tarjetasPorRonda));
      expect(habilidades, {Habilidad.escribir, Habilidad.reconocer});
      expect(nuevas, greaterThan(0));
    });

    test('el ritmo sale de la meta: mitad de nuevo, sobre todo palabras', () {
      for (final (meta, _) in HabitoRepositorio.opcionesMeta) {
        final r = Ritmo.deMeta(meta);
        expect(r.total, meta ~/ 2);
        expect(r.palabras, greaterThanOrEqualTo(r.caracteres));
        expect(r.caracteres, greaterThan(0));
      }
    });
  });

  group('con la base real', () {
    late Directory carpeta;
    late BaseDatos base;
    late Repositorio repo;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      Voz.desactivada = true;
      Sensaciones.desactivadas = true;
    });
    setUp(() async {
      carpeta = await Directory.systemTemp.createTemp('meizi_diario');
      base = await BaseDatos.abrir(carpeta: carpeta.path, cargarContenido: _leerContenido);
      repo = Repositorio(base);
      // Con el camino pendiente, lo nuevo sale de las unidades (camino_test).
      await terminarCamino(base);
    });
    tearDown(() async {
      await base.cerrar();
      await carpeta.delete(recursive: true);
    });

    Future<List<String>> textos(PlanDiario plan) async => [
          for (final e in plan.nuevos)
            switch (e.habilidad) {
              Habilidad.escribir => '写${(await repo.caracter(e.id))!.caracter}',
              Habilidad.reconocer => (await repo.palabra(e.id))!.palabra,
              Habilidad.frase => (await repo.frase(e.id))!.chino,
            },
        ];

    test('el primer día: solo cosas nuevas, del nivel 1 y relacionadas', () async {
      final plan = await repo.planDelDia();
      final ritmo = Ritmo.deMeta(await repo.metaDiaria());
      expect(plan.repasos, isEmpty);
      expect(plan.nuevos.length, ritmo.total);
      final t = await textos(plan);
      final palabras = [for (final x in t.take(ritmo.palabras)) x];
      // Los caracteres para escribir son de las palabras que entran hoy, y de
      // la lista oficial de escritura.
      for (final e in plan.nuevos.where((e) => e.habilidad == Habilidad.escribir)) {
        final c = (await repo.caracter(e.id))!;
        expect(c.nivelEscritura, isNotNull);
        expect(palabras.join(), contains(c.caracter), reason: '${c.caracter} no está en $palabras');
      }
    });

    test('junta los repasos vencidos de las tres cosas, el más atrasado primero', () async {
      final hoy = DateTime(2026, 12, 20, 9);
      final hao = (await repo.caracterPorTexto('好'))!;
      final amigo = (await repo.palabraPorTexto('朋友'))!;
      final frase = (await repo.frases()).first;
      await repo.registrarPalabra(amigo, Calificacion.medio, ahora: hoy.subtract(const Duration(days: 9)));
      await repo.registrarRespuesta(hao, Calificacion.medio, ahora: hoy.subtract(const Duration(days: 6)));
      await repo.registrarFrase(frase, Calificacion.medio, ahora: hoy.subtract(const Duration(days: 4)));
      final plan = await repo.planDelDia(ahora: hoy);
      expect(plan.repasos, [
        Elemento(Habilidad.reconocer, amigo.id),
        Elemento(Habilidad.escribir, hao.id),
        Elemento(Habilidad.frase, frase.id),
      ]);
      expect(plan.nuevos, isNot(contains(Elemento(Habilidad.frase, frase.id))));
    });

    test('lo que ya empezaste hoy se descuenta; al terminar, queda al día', () async {
      final hoy = DateTime(2026, 12, 20, 9);
      final plan = await repo.planDelDia(ahora: hoy);
      for (final e in plan.nuevos) {
        switch (e.habilidad) {
          case Habilidad.escribir:
            await repo.registrarRespuesta((await repo.caracter(e.id))!, Calificacion.medio, ahora: hoy);
          case Habilidad.reconocer:
            await repo.registrarPalabra((await repo.palabra(e.id))!, Calificacion.medio, ahora: hoy);
          case Habilidad.frase:
            await repo.registrarFrase((await repo.frase(e.id))!, Calificacion.medio, ahora: hoy);
        }
      }
      expect((await repo.planDelDia(ahora: hoy)).alDia, isTrue);
      // «Aprender algo más»: otra tanda, sin repetir.
      final mas = await repo.planDelDia(ahora: hoy, deMas: true);
      expect(mas.nuevos.length, plan.nuevos.length);
      expect(mas.nuevos.toSet().intersection(plan.nuevos.toSet()), isEmpty);
      // Pasado mañana vuelven y hay más nuevos.
      final luego = await repo.planDelDia(ahora: hoy.add(const Duration(days: 2)));
      expect(luego.repasos.length, plan.nuevos.length);
      expect(luego.nuevos, isNotEmpty);
    });

    test('los topes de Ajustes y el nivel elegido se respetan', () async {
      await repo.guardarLimiteNuevosPorDia(0);
      await repo.guardarLimitePalabrasPorDia(2);
      await repo.guardarNivelDiario(3);
      final plan = await repo.planDelDia();
      expect(plan.nuevos.where((e) => e.habilidad == Habilidad.escribir), isEmpty);
      final palabras = [for (final e in plan.nuevos) if (e.habilidad == Habilidad.reconocer) e];
      expect(palabras.length, 2);
      expect((await repo.palabra(palabras.first.id))!.nivelHsk, 3);
    });

    test('con muchos repasos atrasados no entra nada nuevo', () async {
      final hoy = DateTime(2026, 12, 20, 9);
      final t = hoy.subtract(const Duration(days: 30)).millisecondsSinceEpoch ~/ 1000;
      final tope = Ritmo.topeRepasos(await repo.metaDiaria());
      await base.db.execute('''
        INSERT INTO progreso_palabras (palabra, intervalo, aciertos_seguidos, veces_visto, estabilidad, dificultad,
                                       proximo_repaso, primera_vez, ultima_vez)
        SELECT palabra, 2, 1, 1, 2.3, 5, $t, $t, $t FROM c.palabras ORDER BY id LIMIT ${tope + 1}
      ''');
      final plan = await repo.planDelDia(ahora: hoy);
      expect(plan.repasos.length, tope + 1);
      expect(plan.nuevos, isEmpty);
    });

    testWidgets('una ronda entera en pantalla: enseña, pregunta y guarda', (tester) async {
      tester.view.physicalSize = const Size(1080, 2160);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => repo.guardarMetaDiaria(10));
      final plan = (await tester.runAsync(repo.planDelDia))!;

      /// La tarjeta que se ve (cada una tiene su propia clave).
      Key? tarjeta() => [
            for (final tipo in [TarjetaEscribir, TarjetaPalabra, TarjetaFrase])
              for (final w in tester.widgetList(find.byType(tipo))) w.key,
          ].firstOrNull;

      /// Hasta que cambie la tarjeta: la base tarda lo que tarde (según qué
      /// más esté haciendo la computadora), no un tiempo fijo.
      Future<void> esperarOtra(Key? antes) async {
        for (var i = 0; i < 400 && tarjeta() == antes; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(tarjeta(), isNot(antes), reason: 'no avanzó');
        await tester.pump(const Duration(milliseconds: 400)); // lo que se anima
      }

      await tester.pumpWidget(DatosApp(repo: repo, child: const MaterialApp(home: PantallaSesion())));
      await esperarOtra(null);

      final vistas = <Type>{};
      var pasos = 0;
      while (find.text('Listo por hoy').evaluate().isEmpty) {
        expect(pasos++, lessThan(60), reason: 'la ronda no termina');
        if (find.byType(TarjetaEscribir).evaluate().isNotEmpty) {
          vistas.add(TarjetaEscribir);
          // Sin dibujar: se da por terminado (los trazos se prueban aparte).
          final lienzo = tester.widget<LienzoEscritura>(find.byType(LienzoEscritura));
          lienzo.onCompletado(0);
          await tester.pump();
        } else if (find.byType(TarjetaFrase).evaluate().isNotEmpty) {
          vistas.add(TarjetaFrase);
          final t = tester.widget<TarjetaFrase>(find.byType(TarjetaFrase));
          if (t.modo == ModoFrase.escuchar) {
            await tester.tap(find.widgetWithText(BotonOpcion, t.frase.traduccion));
            await tester.pump();
          }
        } else {
          vistas.add(TarjetaPalabra);
          if (find.text('Mostrar').evaluate().isNotEmpty) {
            await tester.tap(find.text('Mostrar'));
            await tester.pump();
          }
        }
        final boton = find.text('Siguiente').evaluate().isNotEmpty ? 'Siguiente' : 'Medio';
        await tester.ensureVisible(find.text(boton));
        final antes = tarjeta();
        await tester.tap(find.text(boton));
        await esperarOtra(antes);
      }
      // Cada cosa nueva salió dos veces y quedó guardada una.
      expect(pasos, plan.nuevos.length * 2);
      expect(vistas, contains(TarjetaEscribir));
      expect(vistas, contains(TarjetaPalabra));
      await tester.runAsync(() async {
        expect(await repo.nuevosHoy(), plan.nuevos.where((e) => e.habilidad == Habilidad.escribir).length);
        expect(await repo.nuevasPalabrasHoy(), plan.nuevos.where((e) => e.habilidad == Habilidad.reconocer).length);
      });
      expect(find.text('Aprender algo más'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
