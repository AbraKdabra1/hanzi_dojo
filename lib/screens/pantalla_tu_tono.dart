// ─────────────────────────────────────────────────────────────────────────────
// pantalla_tu_tono.dart — «Tu tono»
//
// Sale una palabra, suena la grabación nativa y se ve la curva de su tono. La
// dices: tu curva se dibuja encima y la app te dice, sílaba por sílaba, si salió
// el tono que tocaba o a cuál se pareció, y qué hacer con la voz; y también si el
// sonido se entendió (widgets/panel_oido.dart). Se puede repetir cuantas veces quieras; cuenta el último intento.
//
// La grabación se analiza en el teléfono (helpers/tono_voz.dart y
// juez_tono.dart) y vive en la memoria hasta que pasas a la siguiente. Solo se
// guarda si salió el tono y a cuál se pareció. Sin permiso de micrófono se puede
// seguir: oyes, repites en voz alta y pasas.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../datos/practica.dart';
import '../datos/repositorio_hablar.dart';
import '../datos/repositorio_practica.dart';
import '../helpers/juez_tono.dart';
import '../helpers/oido.dart';
import '../helpers/pinyin_entrada.dart';
import '../helpers/tono_voz.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comparador.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/grabador.dart';
import '../widgets/grafica_tono.dart';
import '../widgets/panel_oido.dart';
import '../widgets/velocidad_voz.dart';

/// Qué hacer con la voz para que salga cada tono.
String consejoDeTono(int tono) => switch (tono) {
      1 => tr('Alto y parejo, como si sostuvieras una nota.'),
      2 => tr('Sube, como cuando preguntas «¿qué?».'),
      3 => tr('Bájala hasta el fondo y quédate abajo; al final sube un poco.'),
      4 => tr('Déjala caer de golpe, como al decir «¡ya!».'),
      _ => tr('Corta y sin fuerza.'),
    };

class PantallaTuTono extends StatefulWidget {
  const PantallaTuTono({super.key, required this.nivel});

  final int nivel;

  @override
  State<PantallaTuTono> createState() => _PantallaTuTonoState();
}

class _PantallaTuTonoState extends State<PantallaTuTono> {
  static const _porRonda = 10;

  late final Comparador _comparador = Comparador(
    nativa: _decirNativa,
    alGrabar: _alGrabar,
    frase: () => (_actual.palabra.palabra, _actual.palabra.pinyinPorCaracter),
  );

  /// Una o dos sílabas.
  int _silabas = 1;

  /// Para que se vea aunque quede abajo de la pantalla.
  final _panelOido = GlobalKey();
  List<PalabraParaDecir>? _palabras;
  int _indice = 0;
  int _aciertos = 0;

  CurvaTono? _mia;
  ProblemaVoz? _problema;
  List<SilabaJuzgada> _juicio = const [];
  DateTime _inicio = DateTime.now();

  PalabraParaDecir get _actual => _palabras![_indice];

  bool get _bien => _juicio.isNotEmpty && _juicio.every((s) => s.juicio == JuicioTono.bien);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _nuevaRonda());
    _comparador.addListener(_verPanelOido);
  }

  /// Lo último que se enseñó en el panel.
  Revision? _vista;

  void _verPanelOido() {
    final r = _comparador.revision;
    if (identical(r, _vista)) return;
    _vista = r;
    if (!PanelOido.avisa(r)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final donde = _panelOido.currentContext;
      if (donde == null || !donde.mounted) return;
      Scrollable.ensureVisible(donde, alignment: 1, duration: const Duration(milliseconds: 250));
    });
  }

  @override
  void dispose() {
    _comparador.dispose();
    super.dispose();
  }

  Future<void> _nuevaRonda() async {
    setState(() => _palabras = null);
    _comparador.nueva();
    final palabras = await DatosApp.de(context)
        .palabrasParaDecir(nivel: widget.nivel, silabas: _silabas, cantidad: _porRonda);
    if (!mounted) return;
    setState(() {
      _palabras = palabras;
      _indice = 0;
      _aciertos = 0;
    });
    _preparar();
  }

  Future<void> _preparar() async {
    final indice = _indice;
    setState(() {
      _mia = null;
      _problema = null;
      _juicio = const [];
      _inicio = DateTime.now();
    });
    await _comparador.nueva();
    if (mounted && indice == _indice && _indice < (_palabras?.length ?? 0)) _oirNativa();
  }

  Future<void> _oirNativa({bool lento = false}) => _comparador.oir(const [QueSuena.nativa], lento: lento);

  Future<void> _decirNativa({bool lento = false}) async {
    final p = _actual.palabra;
    await Voz.decir(p.palabra, pinyin: p.pinyinPorCaracter, rapidez: lento ? Voz.velocidadLenta : null);
  }

  void _alGrabar() {
    final (curva, problema) = CurvaTono.de(_comparador.voz!);
    setState(() {
      _mia = curva;
      _problema = problema;
      _juicio = curva == null ? const [] : JuezTono.juzgar(curva, _actual.palabra.tonos);
    });
  }

  void _siguiente() {
    if (_juicio.isNotEmpty) {
      if (_bien) _aciertos++;
      DatosApp.de(context).registrarEjercicio(
        TipoEjercicio.decirTono,
        _actual.palabra.claves.join(' '),
        correcto: _bien,
        respuesta: _juicio.map((s) => s.juicio == JuicioTono.bien ? s.esperado : s.parecido).join(' '),
        duracionMs: DateTime.now().difference(_inicio).inMilliseconds,
      );
    }
    setState(() => _indice++);
    _preparar();
  }

  @override
  Widget build(BuildContext context) {
    final palabras = _palabras;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Tu tono'),
          subtitulo: nombreDeNivel(widget.nivel),
          acciones: [
            const BotonVelocidad(),
            BotonReportar(
              donde: () => palabras == null || _indice >= palabras.length
                  ? tr('Tu tono · {0}', [nombreDeNivel(widget.nivel)])
                  : tr('Tu tono · {0} ({1})', [_actual.palabra.palabra, _actual.palabra.pinyin]),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              _selector(),
              Expanded(
                child: palabras == null
                    ? const Center(child: CircularProgressIndicator())
                    : _indice >= palabras.length
                        ? ResumenRonda(
                            aciertos: _aciertos,
                            total: palabras.length,
                            onOtraRonda: _nuevaRonda,
                            deHablar: true,
                          )
                        : _pregunta(context, palabras.length),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selector() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 14),
            ),
            segments: [
              ButtonSegment(value: 1, label: Text(tr('Una sílaba'))),
              ButtonSegment(value: 2, label: Text(tr('Dos sílabas'))),
            ],
            selected: {_silabas},
            onSelectionChanged: (s) {
              if (s.first == _silabas) return;
              _silabas = s.first;
              _nuevaRonda();
            },
          ),
        ),
      );

  Widget _pregunta(BuildContext context, int total) {
    final c = context.colores;
    final p = _actual.palabra;
    return Column(
      children: [
        EncabezadoRonda(indice: _indice, total: total, aciertos: _aciertos),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 6),
                Text(p.palabra, style: const TextStyle(fontSize: 54, height: 1.2)),
                PinyinPorTonos(silabas: p.silabas, tamano: 24),
                const SizedBox(height: 2),
                Text(p.breve,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: c.suave)),
                const SizedBox(height: 10),
                GraficaTono(nativa: _actual.nativa, mia: _mia),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    BotonOirCurva(nativa: true, onTap: _oirNativa, onLento: () => _oirNativa(lento: true)),
                    if (_comparador.voz != null) ...[
                      BotonOirCurva(nativa: false, onTap: () => _comparador.oir(const [QueSuena.tuya])),
                      BotonLasDos(comparador: _comparador),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                _resultado(context),
                PanelOido(key: _panelOido, comparador: _comparador, soloSonido: true),
                AvisoMicrofono(grabador: _comparador.grabador),
              ],
            ),
          ),
        ),
        BotonGrabar(
          grabador: _comparador.grabador,
          texto: _comparador.voz == null ? tr('Toca y dilo') : tr('Dilo otra vez'),
          tamano: 68,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: _comparador.voz == null
                ? TextButton(onPressed: _siguiente, child: Text(tr('Saltar'), style: TextStyle(color: c.suave)))
                : FilledButton(
                    onPressed: _siguiente,
                    child: Text(_indice + 1 < total ? tr('Siguiente') : tr('Ver resultado'),
                        style: const TextStyle(fontSize: 16)),
                  ),
          ),
        ),
      ],
    );
  }

  /// Qué se oyó y qué hacer.
  Widget _resultado(BuildContext context) {
    final c = context.colores;
    final consejo = TextStyle(fontSize: 14, color: c.suave, height: 1.35);
    if (_problema case final problema?) {
      return Text(
        switch (problema) {
          ProblemaVoz.silencio => tr('No te oí. Acerca el teléfono y dilo con más fuerza.'),
          ProblemaVoz.sinTono => tr('No distinguí tu voz del ruido. Prueba en un lugar más callado.'),
        },
        textAlign: TextAlign.center,
        style: consejo,
      );
    }
    if (_juicio.isEmpty) return Text(tr('Oye, mira cómo se mueve la voz y repite.'), style: consejo);
    if (_bien) {
      return Text(tr('¡Ese es!'),
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ColoresRespuesta.bien(context)));
    }
    final silabas = [for (final s in _actual.palabra.silabas) if (s != '_') PinyinEntrada.numAAcentos(s)];
    return Column(
      children: [
        for (final (i, s) in _juicio.indexed)
          if (s.juicio != JuicioTono.bien) ...[
            Text(
              s.juicio == JuicioTono.otro
                  ? tr('{0}: sonó a {1}; es {2}', [silabas[i], _tono(s.parecido), _tono(s.esperado)])
                  : tr('{0}: no se distingue bien; es {1}', [silabas[i], _tono(s.esperado)]),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: s.juicio == JuicioTono.otro ? ColoresRespuesta.mal(context) : c.tinta),
            ),
            Text(consejoDeTono(s.esperado), textAlign: TextAlign.center, style: consejo),
            const SizedBox(height: 6),
          ],
      ],
    );
  }

  static String _tono(int t) => t == 5 ? tr('tono neutro') : tr('{0}.º tono', [t]);
}
