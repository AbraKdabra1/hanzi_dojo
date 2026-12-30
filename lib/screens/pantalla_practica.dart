// ─────────────────────────────────────────────────────────────────────────────
// pantalla_practica.dart — 习 Repasar
//
// Arriba, una sola cola con todos los repasos de hoy (caracteres, palabras y
// frases; pantalla_sesion.dart). Debajo, la práctica libre: escribir por nivel,
// radicales y las frases esenciales (lo que hay que saber decir sí o sí).
// Después, con el nivel HSK que elijas (se recuerda), lo que usa las
// grabaciones de hablantes nativos:
//   · Tonos        → oír una sílaba (o una palabra) y elegir su tono.
//   · Escucha      → oír una palabra y elegir su carácter o su significado.
//   · Vocabulario  → repaso espaciado de las palabras HSK (no solo caracteres).
//   · Pinyin       → ver una palabra y escribir cómo se lee.
// Y al final, los exámenes: el simulacro y el de ubicación.
//
// Un renglón por ejercicio y una línea por renglón. El acento es de los
// repasos, si los hay.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/examen.dart';
import '../datos/repositorio_diario.dart';
import '../datos/repositorio_frases.dart';
import '../datos/repositorio_practica.dart';
import '../datos/sesion_diaria.dart';
import '../tema.dart';
import '../widgets/boton_continuar.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/simbolo.dart';
import 'pantalla_escucha.dart';
import 'pantalla_examen.dart';
import 'pantalla_frases.dart';
import 'pantalla_guiones.dart';
import 'pantalla_pares.dart';
import 'pantalla_pinyin.dart';
import 'pantalla_radicales.dart';
import 'pantalla_seleccion.dart';
import 'pantalla_sesion.dart';
import 'pantalla_teclado.dart';
import 'pantalla_tonos.dart';
import 'pantalla_tu_tono.dart';
import 'pantalla_vocabulario.dart';
import '../idioma.dart';

class PantallaPractica extends StatefulWidget {
  const PantallaPractica({super.key, this.visita = 0});

  /// Cambia cada vez que se vuelve a la pestaña: se recarga.
  final int visita;

  @override
  State<PantallaPractica> createState() => _PantallaPracticaState();
}

class _PantallaPracticaState extends State<PantallaPractica> {
  int _nivel = 1;

  /// Los repasos de hoy (null = cargando).
  PlanDiario? _repasos;

  AvancePalabras? _avance;
  int? _mejorSimulacro;

  /// Frases esenciales: practicadas y total.
  (int, int)? _avanceFrases;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  @override
  void didUpdateWidget(PantallaPractica antes) {
    super.didUpdateWidget(antes);
    if (antes.visita != widget.visita) _cargar();
  }

  Future<void> _cargar() async {
    final repo = DatosApp.de(context);
    final nivel = await repo.nivelPractica();
    final avance = await repo.avancePalabras();
    final simulacros = await repo.mejoresSimulacros();
    final avanceFrases = await repo.avanceFrases();
    final plan = await repo.planDelDia();
    if (!mounted) return;
    setState(() {
      _repasos = PlanDiario(repasos: plan.repasos, nuevos: const []);
      _nivel = nivel;
      _avance = avance.where((a) => a.nivel == nivel).firstOrNull;
      _mejorSimulacro = simulacros[nivel];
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

  String _textoRepasos(PlanDiario plan) {
    if (plan.alDia) return tr('Lo que ya viste vuelve cuando estés por olvidarlo');
    final n = plan.repasos.length;
    return [
      n == 1 ? tr('1 repaso') : tr('{0} repasos', [n]),
      tr('unos {0} min', [plan.minutos]),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final repasos = _repasos;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Repasar')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: BotonContinuar(
                titulo: repasos == null || !repasos.alDia ? tr('Repasar') : tr('Sin repasos por hoy'),
                detalle: repasos == null ? '' : _textoRepasos(repasos),
                pendiente: repasos != null && !repasos.alDia,
                onTap: repasos == null || repasos.alDia ? null : () => _ir(PantallaSesion(plan: repasos)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Text(tr('Práctica libre'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.suave)),
            ),
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '写',
                titulo: tr('Escribir por nivel'),
                detalle: tr('Los 3,000 del HSK, y buscar'),
                onTap: () => _ir(const PantallaSeleccion()),
              ),
              FilaLista(
                hanzi: '打',
                titulo: tr('Escribir con teclado'),
                detalle: tr('Oye una oración y escríbela'),
                onTap: () => _ir(const PantallaTeclado()),
              ),
              FilaLista(
                hanzi: '部',
                titulo: tr('Radicales Kangxi'),
                detalle: tr('Los 214 y sus familias'),
                onTap: () => _ir(const PantallaRadicales()),
              ),
              FilaLista(
                hanzi: '音',
                titulo: tr('Sonidos parecidos'),
                detalle: tr('zh y j, sh y x, b y p…'),
                onTap: () => _ir(const PantallaPares()),
              ),
              FilaLista(
                hanzi: '说',
                titulo: tr('Frases esenciales'),
                detalle: tr('Lo básico para hablar'),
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
                hanzi: '声',
                titulo: tr('Tu tono'),
                detalle: tr('Dilo y mira cómo te salió'),
                onTap: () => _ir(PantallaTuTono(nivel: _nivel)),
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
                detalle: tr('Las palabras del nivel'),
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
              if (_nivel <= PantallaGuiones.ultimoNivel)
                FilaLista(
                  hanzi: '谈',
                  titulo: tr('Practica con alguien'),
                  detalle: tr('Guiones para hablar entre dos'),
                  onTap: () => _ir(PantallaGuiones(nivel: _nivel)),
                ),
            ]),
            const SizedBox(height: 20),
            TarjetaFilas(filas: [
              FilaLista(
                hanzi: '考',
                titulo: tr('Simulacro HSK'),
                detalle: tr('{0} preguntas en {1} minutos', [Examen.preguntasDe(_nivel), Examen.minutosDe(_nivel)]),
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
