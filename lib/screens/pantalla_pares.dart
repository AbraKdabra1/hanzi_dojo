// ─────────────────────────────────────────────────────────────────────────────
// pantalla_pares.dart — «Sonidos parecidos»
//
// Suena una sílaba y hay dos opciones que a quien habla español le suenan casi
// igual (zhī y jī, shān y shāng, bāo y pāo; ver datos/pares.dart). Al contestar
// se explica cómo se pone la boca, se pueden oír las dos cuantas veces quieras y
// grabarte para compararte: la app te dice cuál de las dos sonó a otra cosa, pero
// eso no cuenta para la ronda.
//
// Empieza en el sonido en el que más fallas.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/audio.dart';
import '../datos/datos_app.dart';
import '../datos/pares.dart';
import '../datos/practica.dart';
import '../datos/repositorio_hablar.dart';
import '../datos/repositorio_practica.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comparador.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/grabador.dart';
import '../widgets/panel_oido.dart';
import '../widgets/velocidad_voz.dart';

class PantallaPares extends StatefulWidget {
  const PantallaPares({super.key, this.contraste});

  /// Con cuál empezar (null: el más difícil para ti).
  final Contraste? contraste;

  @override
  State<PantallaPares> createState() => _PantallaParesState();
}

class _PantallaParesState extends State<PantallaPares> {
  static const _porRonda = 10;

  final _azar = Random();

  /// La nativa dice los dos sonidos de la pareja, como tú.
  late final Comparador _comparador = Comparador(
    nativa: _decirPareja,
    alGrabar: () => _comparador.oir(const [QueSuena.tuya, QueSuena.nativa]),
    frase: () {
      final (par, _) = _ronda![_indice];
      return ('${par.a.caracter}${par.b.caracter}', [par.a.pinyin, par.b.pinyin]);
    },
  );

  Contraste _contraste = Contraste.aire;

  /// Cada pregunta y si suena la primera de la pareja.
  List<(ParSonidos, bool)>? _ronda;
  int _indice = 0;
  int _aciertos = 0;

  /// La que elegiste: true, la primera.
  bool? _elegida;
  bool _sonando = false;
  DateTime _inicio = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final contraste = widget.contraste ?? await DatosApp.de(context).contrasteDificil();
      if (!mounted) return;
      _nuevaRonda(contraste ?? _contraste);
    });
  }

  @override
  void dispose() {
    _comparador.dispose();
    super.dispose();
  }

  Future<void> _nuevaRonda(Contraste contraste) async {
    setState(() {
      _contraste = contraste;
      _ronda = null;
    });
    _comparador.nueva();
    final repo = DatosApp.de(context);
    final (_, grabadas) = await Voz.listas();
    final pares = await repo.paresDe(contraste, grabadas);
    if (!mounted || contraste != _contraste) return;
    setState(() {
      _ronda = Contraste.ronda(pares, _porRonda, _azar);
      _indice = 0;
      _aciertos = 0;
    });
    _preparar();
  }

  Future<void> _preparar() async {
    final indice = _indice;
    setState(() {
      _elegida = null;
      _inicio = DateTime.now();
    });
    await _comparador.nueva();
    if (mounted && indice == _indice && _indice < (_ronda?.length ?? 0)) _oirPregunta();
  }

  Future<void> _decirPareja({bool lento = false}) {
    final (par, _) = _ronda![_indice];
    return Voz.tocar(
      [Clip.silaba(par.a.archivo), const Clip.pausa(250), Clip.silaba(par.b.archivo)],
      rapidez: lento ? Voz.velocidadLenta : null,
    );
  }

  SonidoPar get _correcto {
    final (par, primera) = _ronda![_indice];
    return primera ? par.a : par.b;
  }

  Future<void> _oir(SonidoPar s, {bool lento = false}) async {
    await _comparador.grabador.descartar();
    await _comparador.callar();
    if (!mounted) return;
    setState(() => _sonando = true);
    await Voz.tocar([Clip.silaba(s.archivo)], rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  Future<void> _oirPregunta({bool lento = false}) => _oir(_correcto, lento: lento);

  void _elegir(bool primera) {
    final (par, correcta) = _ronda![_indice];
    if (_elegida != null) {
      // Ya contestada: sirve para oír cada una.
      _oir(primera ? par.a : par.b);
      return;
    }
    final bien = primera == correcta;
    setState(() {
      _elegida = primera;
      if (bien) _aciertos++;
    });
    DatosApp.de(context).registrarEjercicio(
      TipoEjercicio.pares,
      '${_contraste.name}:${_correcto.clave}',
      correcto: bien,
      respuesta: (primera ? par.a : par.b).clave,
      duracionMs: DateTime.now().difference(_inicio).inMilliseconds,
    );
    if (!bien) _oirPregunta();
  }

  void _siguiente() {
    setState(() => _indice++);
    _preparar();
  }

  @override
  Widget build(BuildContext context) {
    final ronda = _ronda;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Sonidos parecidos'),
          acciones: [
            const BotonVelocidad(),
            BotonReportar(
              donde: () => ronda == null || _indice >= ronda.length
                  ? tr('Sonidos parecidos · {0}', [_contraste.nombre])
                  : tr('Sonidos parecidos · {0} ({1})', [_contraste.nombre, _correcto.clave]),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              _selector(context),
              Expanded(
                child: ronda == null
                    ? const Center(child: CircularProgressIndicator())
                    : _indice >= ronda.length
                        ? ResumenRonda(
                            aciertos: _aciertos,
                            total: ronda.length,
                            onOtraRonda: () => _nuevaRonda(_contraste),
                            detalle: _aciertos < ronda.length ? _contraste.consejo : null,
                          )
                        : _pregunta(context, ronda.length),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selector(BuildContext context) {
    final c = context.colores;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
      child: Row(
        children: [
          for (final x in Contraste.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(x.nombre),
                selected: x == _contraste,
                showCheckmark: false,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: x == _contraste ? c.textoBoton : c.tinta),
                selectedColor: c.boton,
                backgroundColor: c.tarjeta,
                side: BorderSide(color: x == _contraste ? c.boton : c.bordeLienzo),
                onSelected: (_) => _nuevaRonda(x),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pregunta(BuildContext context, int total) {
    final c = context.colores;
    final (par, correcta) = _ronda![_indice];
    final contestada = _elegida != null;
    return Column(
      children: [
        EncabezadoRonda(indice: _indice, total: total, aciertos: _aciertos),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                const SizedBox(height: 12),
                BotonEscuchar(
                    onEscuchar: _oirPregunta, onLento: () => _oirPregunta(lento: true), sonando: _sonando),
                const SizedBox(height: 14),
                Text(
                  !contestada
                      ? tr('¿Cuál escuchaste?')
                      : _elegida == correcta
                          ? tr('¡Correcto!')
                          : tr('Era {0}', [_correcto.pinyin]),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: contestada ? FontWeight.w700 : FontWeight.w400,
                    color: !contestada
                        ? c.suave
                        : _elegida == correcta
                            ? ColoresRespuesta.bien(context)
                            : ColoresRespuesta.mal(context),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _opcion(context, par.a, true, correcta)),
                    const SizedBox(width: 12),
                    Expanded(child: _opcion(context, par.b, false, correcta)),
                  ],
                ),
                if (contestada) ...[
                  const SizedBox(height: 14),
                  Text(_contraste.consejo,
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.suave, height: 1.4)),
                  const SizedBox(height: 4),
                  BotonGrabar(grabador: _comparador.grabador, texto: tr('Di las dos y compárate'), tamano: 60),
                  ListenableBuilder(
                    listenable: _comparador,
                    builder: (context, _) => _comparador.voz == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              children: [PanelOido(comparador: _comparador), PanelComparar(comparador: _comparador)],
                            ),
                          ),
                  ),
                  AvisoMicrofono(grabador: _comparador.grabador),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        if (contestada)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: _siguiente,
                child: Text(_indice + 1 < total ? tr('Siguiente') : tr('Ver resultado'),
                    style: const TextStyle(fontSize: 16)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _opcion(BuildContext context, SonidoPar s, bool primera, bool correcta) {
    final contestada = _elegida != null;
    return GestureDetector(
      // Después de contestar, tocar una opción la vuelve a decir.
      onTap: contestada ? () => _elegir(primera) : null,
      child: BotonOpcion(
        alto: 128,
        estado: !contestada
            ? EstadoOpcion.normal
            : primera == correcta
                ? EstadoOpcion.correcta
                : primera == _elegida
                    ? EstadoOpcion.incorrecta
                    : EstadoOpcion.normal,
        onTap: () => _elegir(primera),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.pinyin, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            Text(s.caracter, style: const TextStyle(fontSize: 28)),
            if (contestada)
              Text(s.significado.split(';').first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: context.colores.suave)),
          ],
        ),
      ),
    );
  }
}
