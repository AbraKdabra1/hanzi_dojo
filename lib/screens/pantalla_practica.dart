// ─────────────────────────────────────────────────────────────────────────────
// pantalla_practica.dart — Practicar con audio (fase 5)
//
// Primero, las frases esenciales (pantalla_frases.dart): lo que hay que saber
// decir sí o sí, sin importar el nivel.
// Después, con el nivel HSK que elijas (se recuerda), lo que usa las
// grabaciones de hablantes nativos:
//   · Tonos        → oír una sílaba (o una palabra) y elegir su tono.
//   · Escucha      → oír una palabra y elegir su carácter o su significado.
//   · Vocabulario  → repaso espaciado de las palabras HSK (no solo caracteres).
//   · Pinyin       → ver una palabra y escribir cómo se lee.
// Y al final, los exámenes: el simulacro y el de ubicación.
//
// Un renglón por ejercicio y una línea por renglón. Solo se marca con el
// acento lo que tiene algo por repasar hoy (lo primero que haya).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/repositorio_frases.dart';
import '../datos/repositorio_practica.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/simbolo.dart';
import 'pantalla_escucha.dart';
import 'pantalla_examen.dart';
import 'pantalla_frases.dart';
import 'pantalla_pinyin.dart';
import 'pantalla_tonos.dart';
import 'pantalla_vocabulario.dart';
import '../idioma.dart';

class PantallaPractica extends StatefulWidget {
  const PantallaPractica({super.key});

  @override
  State<PantallaPractica> createState() => _PantallaPracticaState();
}

class _PantallaPracticaState extends State<PantallaPractica> {
  int _nivel = 1;

  /// Palabras por repasar hoy.
  int _pendientes = 0;
  AvancePalabras? _avance;
  int? _mejorSimulacro;

  /// Frases esenciales: por repasar hoy, practicadas y total.
  int _frasesPendientes = 0;
  (int, int)? _avanceFrases;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final repo = DatosApp.de(context);
    final nivel = await repo.nivelPractica();
    final pendientes = await repo.palabrasPendientes();
    final avance = await repo.avancePalabras();
    final simulacros = await repo.mejoresSimulacros();
    final frasesPendientes = await repo.frasesPendientes();
    final avanceFrases = await repo.avanceFrases();
    if (!mounted) return;
    setState(() {
      _nivel = nivel;
      _pendientes = pendientes;
      _avance = avance.where((a) => a.nivel == nivel).firstOrNull;
      _mejorSimulacro = simulacros[nivel];
      _frasesPendientes = frasesPendientes;
      _avanceFrases = (
        avanceFrases.fold(0, (n, a) => n + a.estudiadas),
        avanceFrases.fold(0, (n, a) => n + a.total),
      );
    });
  }

  Future<void> _cambiarNivel(int nivel) async {
    setState(() => _nivel = nivel);
    await DatosApp.de(context).guardarNivelPractica(nivel);
    await _cargar();
  }

  Future<void> _ir(Widget pantalla) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));
    _cargar();
  }

  static String _porRepasar(int n) => tr('{0} por repasar hoy', [n]);

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Practicar')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
          children: [
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '说',
                titulo: tr('Frases esenciales'),
                detalle: _frasesPendientes > 0 ? _porRepasar(_frasesPendientes) : tr('Lo básico para hablar'),
                sigue: _frasesPendientes > 0,
                dato: switch (_avanceFrases) {
                  (final practicadas, final total) when total > 0 => '$practicadas / $total',
                  _ => null,
                },
                onTap: () => _ir(const PantallaFrases()),
              ),
            ]),
            const SizedBox(height: 20),
            SelectorNivel(nivel: _nivel, onCambio: _cambiarNivel),
            const SizedBox(height: 12),
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '调',
                titulo: tr('Tonos'),
                detalle: tr('Oye una sílaba y elige su tono'),
                onTap: () => _ir(PantallaTonos(nivel: _nivel)),
              ),
              FilaLista(
                hanzi: '听',
                titulo: tr('Escucha'),
                detalle: tr('Oye una palabra y elige cuál es'),
                onTap: () => _ir(PantallaEscucha(nivel: _nivel)),
              ),
              FilaLista(
                hanzi: '词',
                titulo: tr('Vocabulario'),
                detalle: _pendientes > 0 ? _porRepasar(_pendientes) : tr('Las palabras del nivel'),
                sigue: _pendientes > 0 && _frasesPendientes == 0,
                dato: switch (_avance) {
                  final a? => '${a.estudiadas} / ${a.total}',
                  _ => null,
                },
                onTap: () => _ir(PantallaVocabulario(nivel: _nivel)),
              ),
              FilaLista(
                hanzi: '拼',
                titulo: tr('Pinyin'),
                detalle: tr('Escribe cómo se lee'),
                onTap: () => _ir(PantallaPinyin(nivel: _nivel)),
              ),
            ]),
            const SizedBox(height: 20),
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '考',
                titulo: tr('Simulacro HSK'),
                detalle: tr('30 preguntas en 12 minutos'),
                dato: _mejorSimulacro == null ? null : tr('Mejor: {0}', [_mejorSimulacro]),
                onTap: () => _ir(PantallaExamen.simulacro(nivel: _nivel)),
              ),
              FilaLista(
                hanzi: '测',
                titulo: tr('Examen de ubicación'),
                detalle: tr('Para saber por dónde empezar'),
                onTap: () => _ir(const PantallaExamen.ubicacion()),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
              child: Text(
                tr('Mantén presionado un botón de sonido para oírlo más lento.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.tenue, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
