// ─────────────────────────────────────────────────────────────────────────────
// pantalla_examen.dart — Simulacro HSK y examen de ubicación (fase 7)
//
// Simulacro del nivel elegido (cuántas preguntas y minutos, en
// datos/examen.dart), sin ver si acertaste hasta el final. Al terminar:
// calificación de 0 a 100 (se aprueba con 60), aciertos por sección y lo que
// fallaste, para repasarlo. En los niveles con camino se ofrece después la
// parte oral, que no cuenta.
//
// Ubicación: empieza en HSK 1 y sube mientras aciertes 4 de 5. Al final te
// dice en qué nivel empezar y lo deja elegido para la práctica con audio.
//
// "No lo sé" cuenta como error: es mejor que adivinar para que el resultado
// diga la verdad.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../datos/audio.dart';
import '../datos/datos_app.dart';
import '../datos/examen.dart';
import '../datos/frases.dart';
import '../datos/modelos.dart';
import '../datos/repositorio_camino.dart';
import '../datos/repositorio_diario.dart';
import '../datos/repositorio_practica.dart';
import '../helpers/reconocedor.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/ejercicio.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/lienzo_libre.dart';
import '../widgets/simbolo.dart';
import '../widgets/tarjeta_frase.dart' show FichasParaOrdenar;
import '../widgets/tarjeta_lectura.dart' show TextoParaLeer;
import '../widgets/tarjeta_vidrio.dart';
import '../widgets/velocidad_voz.dart';
import 'pantalla_parrafo.dart';
import 'pantalla_parte_oral.dart';

class PantallaExamen extends StatefulWidget {
  /// Simulacro del nivel [nivel] (1-7).
  const PantallaExamen.simulacro({super.key, required int this.nivel});

  /// Examen de ubicación.
  const PantallaExamen.ubicacion({super.key}) : nivel = null;

  final int? nivel;

  bool get esUbicacion => nivel == null;

  @override
  State<PantallaExamen> createState() => _PantallaExamenState();
}

class _PantallaExamenState extends State<PantallaExamen> {
  final _azar = Random();
  final _reloj = Stopwatch();
  final _segundos = ValueNotifier<int>(0);
  Timer? _tic;

  bool _cargando = true;
  bool _terminado = false;
  bool _sonando = false;
  final List<PreguntaExamen> _preguntas = [];
  final List<int?> _respuestas = [];

  /// Lo que escribiste en las que se escriben, para verlo al final.
  final Map<int, String> _escrito = {};
  int _indice = 0;

  /// Ubicación: nivel que se está preguntando y aciertos de cada nivel.
  int _nivelActual = 1;
  final List<int> _aciertosPorNivel = [];
  int? _mejorAnterior;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _empezar());
  }

  @override
  void dispose() {
    _tic?.cancel();
    _segundos.dispose();
    Voz.detener();
    super.dispose();
  }

  Future<void> _empezar() async {
    final repo = DatosApp.de(context);
    setState(() {
      _cargando = true;
      _terminado = false;
      _preguntas.clear();
      _respuestas.clear();
      _escrito.clear();
      _aciertosPorNivel.clear();
      _indice = 0;
      _nivelActual = 1;
    });
    if (widget.esUbicacion) {
      await _agregarNivel(1);
    } else {
      final nivel = widget.nivel!;
      _mejorAnterior = (await repo.mejoresSimulacros())[nivel];
      if (Examen.formatosNuevos[nivel] case final formato?) {
        final palabras = await repo.palabrasDeUnidades(nivel * 100, nivel * 100 + 99);
        final oraciones = await repo.oracionesDelCamino(nivel);
        _preguntas.addAll(Examen.simulacroNuevo(formato, palabras, oraciones, _azar,
            textos: await repo.lecturasDelCamino(nivel), aMano: await repo.caracteresAMano(nivel)));
        // Que ya esté listo al llegar a la parte escrita.
        if (formato.escritura > 0) unawaited(ModelosReconocimiento.de(repo));
      } else {
        final conAudio = await repo.palabrasAlAzar(nivel: nivel, conAudio: true, cantidad: 40);
        final todas = await repo.palabrasAlAzar(nivel: nivel, cantidad: 200);
        _preguntas.addAll(Examen.simulacro(conAudio, todas, _azar));
      }
      _respuestas.addAll(List.filled(_preguntas.length, null));
    }
    if (!mounted) return;
    _reloj
      ..reset()
      ..start();
    _tic?.cancel();
    _tic = Timer.periodic(const Duration(seconds: 1), (_) {
      _segundos.value = _reloj.elapsed.inSeconds;
      if (!widget.esUbicacion && _reloj.elapsed.inMinutes >= _minutos && !_terminado) {
        _terminar();
      }
    });
    setState(() => _cargando = false);
    _alMostrar();
  }

  int get _minutos => Examen.minutosDe(widget.nivel ?? 1);

  Future<void> _agregarNivel(int nivel) async {
    final repo = DatosApp.de(context);
    final conAudio = await repo.palabrasAlAzar(nivel: nivel, conAudio: true, cantidad: 20);
    final todas = await repo.palabrasAlAzar(nivel: nivel, cantidad: 120);
    final nuevas = Examen.ubicacion(conAudio, todas, _azar);
    _preguntas.addAll(nuevas);
    _respuestas.addAll(List.filled(nuevas.length, null));
    _nivelActual = nivel;
  }

  void _alMostrar() {
    if (_indice < _preguntas.length && _preguntas[_indice].suena) _escuchar();
  }

  Future<void> _escuchar({bool lento = false}) async {
    final q = _preguntas[_indice];
    final rapidez = lento ? Voz.velocidadLenta : null;
    setState(() => _sonando = true);
    if (q.clase == ClasePregunta.palabra) {
      await Voz.tocar([Clip.palabra(Audio.nombrePalabra(q.chino))], rapidez: rapidez);
    } else {
      await Voz.decir(q.chino, pinyin: q.silabas, rapidez: rapidez);
    }
    if (mounted) setState(() => _sonando = false);
  }

  Future<void> _responder(int? opcion) async {
    if (_terminado) return;
    _respuestas[_indice] = opcion;
    final siguiente = _indice + 1;

    if (widget.esUbicacion && siguiente % Examen.preguntasUbicacion == 0) {
      // Terminó un nivel: ¿pasa al siguiente?
      final desde = siguiente - Examen.preguntasUbicacion;
      var aciertos = 0;
      for (var k = desde; k < siguiente; k++) {
        if (_respuestas[k] == _preguntas[k].correcta) aciertos++;
      }
      _aciertosPorNivel.add(aciertos);
      if (aciertos >= Examen.aciertosParaPasar && _nivelActual < 7) {
        setState(() => _cargando = true);
        await _agregarNivel(_nivelActual + 1);
        if (!mounted) return;
        setState(() {
          _cargando = false;
          _indice = siguiente;
        });
        _alMostrar();
      } else {
        _terminar();
      }
      return;
    }
    if (siguiente >= _preguntas.length) {
      _terminar();
      return;
    }
    setState(() => _indice = siguiente);
    _alMostrar();
  }

  /// Una de las que se escriben: [texto] es lo que se ve al final.
  void _responderEscrita(bool bien, String texto) {
    _escrito[_indice] = texto;
    _responder(bien ? PreguntaExamen.bien : PreguntaExamen.mal);
  }

  Future<void> _responderTrazos(List<List<Offset>> trazos) async {
    final q = _preguntas[_indice];
    final modelos = await ModelosReconocimiento.de(DatosApp.de(context));
    if (!mounted || _terminado || _preguntas[_indice] != q) return;
    final parecidos = Reconocedor.buscar(trazos, modelos, cuantos: Examen.parecidosQueValen);
    _responderEscrita(parecidos.contains(q.caracter), parecidos.firstOrNull ?? '');
  }

  int get _aciertos {
    var n = 0;
    for (var k = 0; k < _preguntas.length; k++) {
      if (_respuestas[k] == _preguntas[k].correcta) n++;
    }
    return n;
  }

  void _terminar() {
    if (_terminado) return;
    _reloj.stop();
    _tic?.cancel();
    Voz.detener();
    final repo = DatosApp.de(context);
    if (widget.esUbicacion) {
      final nivel = Examen.nivelSugerido(_aciertosPorNivel);
      repo.registrarEjercicio(Examen.tipo, Examen.elementoUbicacion,
          correcto: true, respuesta: '$nivel', duracionMs: _reloj.elapsedMilliseconds);
      repo.guardarNivelPractica(nivel);
      repo.guardarNivelDiario(nivel);
    } else {
      final nota = Examen.calificacion(_aciertos, _preguntas.length);
      repo.registrarEjercicio(Examen.tipo, Examen.elementoSimulacro(widget.nivel!),
          correcto: nota >= Examen.aprobado, respuesta: '$nota', duracionMs: _reloj.elapsedMilliseconds);
    }
    setState(() => _terminado = true);
  }

  @override
  Widget build(BuildContext context) {
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: widget.esUbicacion ? tr('Examen de ubicación') : tr('Simulacro {0}', [nombreDeNivel(widget.nivel!)]),
          acciones: [
            if (!_terminado && !_cargando && !widget.esUbicacion)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ValueListenableBuilder<int>(
                    valueListenable: _segundos,
                    builder: (context, s, _) {
                      final restan = max(0, _minutos * 60 - s);
                      return Text(
                        '${restan ~/ 60}:${(restan % 60).toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: restan < 60 ? ColoresRespuesta.mal(context) : context.colores.suave,
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (!_terminado && !_cargando && _indice < _preguntas.length && _preguntas[_indice].suena)
              const BotonVelocidad(),
            BotonReportar(donde: () {
              final titulo = widget.esUbicacion ? tr('Examen de ubicación') : tr('Simulacro {0}', [nombreDeNivel(widget.nivel!)]);
              if (_indice >= _preguntas.length) return titulo;
              final q = _preguntas[_indice];
              return tr('{0} · pregunta {1}: {2} ({3})', [titulo, _indice + 1, q.chino, q.pinyin]);
            }),
          ],
        ),
        body: SafeArea(top: false, child: _cuerpo(context)),
      ),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_preguntas.isEmpty) {
      return MensajeCentrado(simbolo: '空', titulo: tr('No hay palabras en este nivel'));
    }
    if (_terminado) return widget.esUbicacion ? _resultadoUbicacion(context) : _resultadoSimulacro(context);

    final c = context.colores;
    final q = _preguntas[_indice];
    final total = _preguntas.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: c.separador, borderRadius: BorderRadius.circular(10)),
                child: Text(q.seccion.nombre, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              if (widget.esUbicacion) EtiquetaNivel(nivel: _nivelActual),
              const Spacer(),
              Text(widget.esUbicacion ? '${_indice % Examen.preguntasUbicacion + 1} / ${Examen.preguntasUbicacion}' : '${_indice + 1} / $total',
                  style: TextStyle(fontSize: 13, color: c.suave, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LinearProgressIndicator(
            value: widget.esUbicacion
                ? (_indice % Examen.preguntasUbicacion) / Examen.preguntasUbicacion
                : _indice / total,
            minHeight: 5,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: c.separador,
            color: c.tinta,
          ),
        ),
        Expanded(
          child: q.clase.seEscribe
              ? ParaEscribir(
                  key: ValueKey(_indice), pregunta: q, onOrdenada: _responderEscrita, onTrazos: _responderTrazos)
              : _conOpciones(context, q),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextButton(onPressed: () => _responder(null), child: Text(tr('No lo sé'))),
        ),
      ],
    );
  }

  Widget _conOpciones(BuildContext context, PreguntaExamen q) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 150),
            child: Center(child: _enunciado(context, q)),
          ),
          const SizedBox(height: 12),
          if (!q.clase.enChino)
            for (var i = 0; i < q.opciones.length; i++) ...[
              BotonOpcion(
                alto: 54,
                estado: EstadoOpcion.normal,
                onTap: () => _responder(i),
                child: Text(q.opciones[i],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15)),
              ),
              const SizedBox(height: 10),
            ]
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < q.opciones.length; i++)
                  SizedBox(
                    width: 140,
                    child: BotonOpcion(
                      alto: 80,
                      estado: EstadoOpcion.normal,
                      onTap: () => _responder(i),
                      child: Text(q.opciones[i], style: TextStyle(fontSize: q.opciones[i].length > 2 ? 26 : 32)),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _enunciado(BuildContext context, PreguntaExamen q) {
    final c = context.colores;
    final esOracion = q.clase == ClasePregunta.frase || q.clase == ClasePregunta.verdad;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...switch (q.clase) {
          _ when q.suena => [
              BotonEscuchar(onEscuchar: _escuchar, onLento: () => _escuchar(lento: true), sonando: _sonando, tamano: 80),
              if (q.clase == ClasePregunta.verdad) ...[
                const SizedBox(height: 12),
                Text(q.enunciado,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
              ],
              if (q.clase == ClasePregunta.texto) const SizedBox(height: 6),
            ],
          ClasePregunta.texto => [TextoParaLeer(q.chino), const SizedBox(height: 8)],
          ClasePregunta.escritura => [
              PinyinPorTonos(silabas: q.silabas, tamano: 30),
              const SizedBox(height: 6),
              Text(q.significado,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, color: c.tinta)),
            ],
          ClasePregunta.hueco => [
              Text(q.enunciado, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, height: 1.4)),
              const SizedBox(height: 6),
              Text(q.significado, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
            ],
          _ => [
              Text(q.chino,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: esOracion ? 28 : (q.chino.length > 3 ? 44 : 60), height: 1.3)),
            ],
        },
        const SizedBox(height: 8),
        if (q.clase == ClasePregunta.texto)
          Text(q.enunciado,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w600))
        else
          Text(
            switch (q.clase) {
              ClasePregunta.verdad => tr('¿Es lo que escuchas?'),
              ClasePregunta.escritura => tr('¿Cómo se escribe?'),
              ClasePregunta.hueco => tr('¿Qué palabra falta?'),
              _ => q.suena ? tr('¿Qué significa lo que escuchas?') : tr('¿Qué significa?'),
            },
            style: TextStyle(fontSize: 14, color: c.suave),
          ),
      ],
    );
  }

  Widget _resultadoSimulacro(BuildContext context) {
    final c = context.colores;
    final nota = Examen.calificacion(_aciertos, _preguntas.length);
    final aprobo = nota >= Examen.aprobado;
    final minutos = _reloj.elapsed.inMinutes;
    final segundos = _reloj.elapsed.inSeconds % 60;
    final errores = [
      for (var k = 0; k < _preguntas.length; k++)
        if (_respuestas[k] != _preguntas[k].correcta) (k, _preguntas[k], _respuestas[k]),
    ];
    Text elegiste(int k, PreguntaExamen q, int? r) => Text(
          r == null
              ? tr('No respondiste')
              : q.clase.seEscribe
                  ? tr('Escribiste: {0}', [_escrito[k] ?? ''])
                  : tr('Elegiste: {0}', [q.opciones[r]]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: ColoresRespuesta.mal(context)),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        TarjetaVidrio(
          child: Column(
            children: [
              Text('$nota',
                  style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w700,
                      color: aprobo ? ColoresRespuesta.bien(context) : ColoresRespuesta.mal(context))),
              Text(aprobo ? tr('¡Aprobado! (se aprueba con {0})', [Examen.aprobado]) : tr('Aún no: se aprueba con {0}', [Examen.aprobado]),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.tinta)),
              const SizedBox(height: 4),
              Text(tr('{0} de {1} correctas · {2}:{3}', [_aciertos, _preguntas.length, minutos, segundos.toString().padLeft(2, '0')]),
                  style: TextStyle(fontSize: 13, color: c.suave)),
              if (_mejorAnterior != null)
                Text(tr('Tu mejor calificación anterior: {0}', [_mejorAnterior]),
                    style: TextStyle(fontSize: 12, color: c.tenue)),
              const SizedBox(height: 12),
              for (final s in SeccionExamen.values) _filaSeccion(context, s),
            ],
          ),
        ),
        if (errores.isNotEmpty) ...[
          const SizedBox(height: 12),
          TarjetaVidrio(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Para repasar'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final (k, q, r) in errores)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: q.clave.startsWith('palabra:')
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 70, child: Text(q.chino, style: const TextStyle(fontSize: 22))),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    PinyinPorTonos(silabas: q.silabas, tamano: 14),
                                    Text(q.significado,
                                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                                    elegiste(k, q, r),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(q.chino, style: const TextStyle(fontSize: 19)),
                              Text(q.pinyin, style: TextStyle(fontSize: 13, color: c.suave)),
                              Text(q.significado, style: const TextStyle(fontSize: 13)),
                              if (q.clase == ClasePregunta.texto)
                                Text('${q.enunciado} ${q.opciones[q.correcta]}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              if (q.clase == ClasePregunta.trazar)
                                Text(tr('Faltaba: {0}', [q.caracter]),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              elegiste(k, q, r),
                            ],
                          ),
                  ),
              ],
            ),
          ),
        ],
        if (Examen.formatosNuevos[widget.nivel] case final formato?) ...[
          const SizedBox(height: 12),
          TarjetaFilas(margen: 0, filas: [
            if (formato.conParrafo)
              FilaLista(
                hanzi: '写',
                titulo: tr('Un párrafo'),
                detalle: tr('Lo escribes y lo comparas. No cuenta'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => PantallaParrafo(nivel: widget.nivel!)),
                ),
              ),
            FilaLista(
              hanzi: '说',
              titulo: tr('Parte oral'),
              detalle: tr('Cinco oraciones en voz alta. No cuenta'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => PantallaParteOral(nivel: widget.nivel!)),
              ),
            ),
          ]),
        ],
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: _empezar,
              icon: const Icon(Icons.replay_rounded),
              label: Text(tr('Otro simulacro')),
            ),
            OutlinedButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Terminar'))),
          ],
        ),
      ],
    );
  }

  Widget _filaSeccion(BuildContext context, SeccionExamen s) {
    final c = context.colores;
    var total = 0, bien = 0;
    for (var k = 0; k < _preguntas.length; k++) {
      if (_preguntas[k].seccion != s) continue;
      total++;
      if (_respuestas[k] == _preguntas[k].correcta) bien++;
    }
    if (total == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 96, child: Text(s.nombre, style: const TextStyle(fontSize: 13))),
          Expanded(
            child: LinearProgressIndicator(
              value: bien / total,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: c.separador,
              color: ColoresRespuesta.bien(context),
            ),
          ),
          const SizedBox(width: 8),
          Text('$bien / $total', style: TextStyle(fontSize: 12, color: c.tenue)),
        ],
      ),
    );
  }

  Widget _resultadoUbicacion(BuildContext context) {
    final c = context.colores;
    final nivel = Examen.nivelSugerido(_aciertosPorNivel);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        TarjetaVidrio(
          child: Column(
            children: [
              Text(tr('Tu nivel para empezar'), style: TextStyle(fontSize: 15, color: c.suave)),
              const SizedBox(height: 4),
              Text(nombreDeNivel(nivel),
                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: c.tinta)),
              const SizedBox(height: 8),
              Text(
                tr('Desde hoy, lo nuevo de «Continuar» y la práctica salen de este nivel. Se cambia en Ajustes.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: c.suave, height: 1.35),
              ),
              const SizedBox(height: 12),
              for (final (i, a) in _aciertosPorNivel.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      EtiquetaNivel(nivel: i + 1),
                      const SizedBox(width: 10),
                      if (a >= Examen.aciertosParaPasar)
                        Icon(Icons.check_rounded, size: 18, color: c.bien, semanticLabel: tr('Aprobado')),
                      const Spacer(),
                      Text('$a / ${Examen.preguntasUbicacion}', style: TextStyle(fontSize: 13, color: c.suave)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(child: FilledButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Listo')))),
      ],
    );
  }
}

/// Las que se escriben: poner en orden las palabras o trazar el carácter que
/// falta. Aquí no se dice si está bien.
class ParaEscribir extends StatefulWidget {
  const ParaEscribir({super.key, required this.pregunta, required this.onOrdenada, required this.onTrazos});

  final PreguntaExamen pregunta;
  final void Function(bool bien, String texto) onOrdenada;
  final Future<void> Function(List<List<Offset>> trazos) onTrazos;

  @override
  State<ParaEscribir> createState() => _ParaEscribirState();
}

class _ParaEscribirState extends State<ParaEscribir> {
  final List<int> _puestas = [];
  final _trazos = TrazosLibres();
  bool _enviada = false;

  @override
  void dispose() {
    _trazos.dispose();
    super.dispose();
  }

  void _enviar() {
    if (_enviada) return;
    setState(() => _enviada = true);
    final q = widget.pregunta;
    if (q.armar case final ArmarFrase a?) {
      final puestas = [for (final i in _puestas) a.fichas[i]];
      widget.onOrdenada(a.esCorrecta(puestas), puestas.map((p) => p.chino).join(' '));
    } else {
      widget.onTrazos(_trazos.lista);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.pregunta;
    final armar = q.armar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        children: [
          Expanded(
            child: armar != null
                ? SingleChildScrollView(
                    child: Column(
                      children: [
                        _pregunta(q.significado, tr('Pon las palabras en orden')),
                        FichasParaOrdenar(
                          fichas: armar.fichas,
                          puestas: _puestas,
                          onTocar: _enviada
                              ? null
                              : (i) => setState(() {
                                    if (!_puestas.remove(i)) _puestas.add(i);
                                  }),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      Text(q.enunciado,
                          textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, height: 1.35)),
                      const SizedBox(height: 4),
                      _pregunta(q.significado, tr('Escribe a mano el carácter que falta')),
                      Expanded(
                        child: Center(
                          child: AspectRatio(aspectRatio: 1, child: LienzoLibre(trazos: _trazos)),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (armar == null) ...[
                IconButton(
                    tooltip: tr('Deshacer trazo'), onPressed: _trazos.deshacer, icon: const Icon(Icons.undo_rounded)),
                IconButton(
                    tooltip: tr('Borrar'), onPressed: _trazos.borrar, icon: const Icon(Icons.delete_outline_rounded)),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: ListenableBuilder(
                    listenable: _trazos,
                    builder: (context, _) {
                      final lista = armar != null
                          ? _puestas.length == armar.fichas.length
                          : _trazos.lista.isNotEmpty;
                      return FilledButton(
                        onPressed: lista && !_enviada ? _enviar : null,
                        child: Text(tr('Siguiente'), style: const TextStyle(fontSize: 16)),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pregunta(String significado, String que) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          children: [
            Text(significado,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(que, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: context.colores.suave)),
          ],
        ),
      );
}
