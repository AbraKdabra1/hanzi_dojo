// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_dialogo.dart — El diálogo de una unidad del camino
//
//   TarjetaDialogo → se oye completo, línea por línea (se marca la que suena).
//                    El pinyin y la traducción se pueden quitar y poner.
//   TarjetaDecir   → te toca un papel: la otra persona suena sola y tú dices
//                    tus líneas en voz alta; luego oyes cómo suena y sigues o
//                    la repites. Si quieres, te grabas: oyes tu voz y enseguida
//                    el modelo, y puedes volver a oír cada una o las dos
//                    seguidas (comparador.dart). La app te dice qué se entendió
//                    (panel_oido.dart).
//
// Cada quien tiene su voz grabada (assets/audio/oraciones.txt). Con la
// voz del teléfono, la segunda persona habla un poco más grave.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'comparador.dart';
import 'ejercicio.dart';
import 'grabador.dart';
import 'panel_oido.dart';

/// Quién habla primero va a la izquierda; los demás, a la derecha.
bool _esPrimera(List<OracionCamino> dialogo, OracionCamino linea) => linea.quien == dialogo.first.quien;

/// Dice una línea y avisa al terminar. false si la interrumpieron.
Future<bool> _decir(List<OracionCamino> dialogo, OracionCamino linea, {bool lento = false}) => Voz.leerResaltando(
      linea.chino,
      pinyin: linea.silabas,
      alSonar: (_, _) {},
      rapidez: lento ? Voz.velocidadLenta : null,
      tono: _esPrimera(dialogo, linea) ? 1.1 : 0.8,
    );

class TarjetaDialogo extends StatefulWidget {
  const TarjetaDialogo({super.key, required this.titulo, required this.dialogo, required this.onSiguiente});

  final String titulo;
  final List<OracionCamino> dialogo;
  final VoidCallback onSiguiente;

  @override
  State<TarjetaDialogo> createState() => _TarjetaDialogoState();
}

class _TarjetaDialogoState extends State<TarjetaDialogo> {
  bool _conPinyin = true;
  bool _conTraduccion = false;

  /// La línea que suena.
  int? _sonando;

  /// Cada vez que se pide oír algo, lo anterior deja de seguir.
  int _turno = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _todo();
    });
  }

  @override
  void dispose() {
    _turno++;
    Voz.detener();
    super.dispose();
  }

  Future<void> _oir(Iterable<int> lineas, {bool lento = false}) async {
    final turno = ++_turno;
    for (final i in lineas) {
      setState(() => _sonando = i);
      final siguio = await _decir(widget.dialogo, widget.dialogo[i], lento: lento);
      if (!mounted || turno != _turno) return;
      if (!siguio) break;
    }
    setState(() => _sonando = null);
  }

  Future<void> _todo({bool lento = false}) => _oir(Iterable.generate(widget.dialogo.length), lento: lento);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              children: [
                Text(widget.titulo,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                BotonEscuchar(
                    onEscuchar: _todo, onLento: () => _todo(lento: true), sonando: _sonando != null, tamano: 72),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    InterruptorTexto(
                      texto: tr('Pinyin'),
                      activo: _conPinyin,
                      onCambio: (si) => setState(() => _conPinyin = si),
                    ),
                    const SizedBox(width: 10),
                    InterruptorTexto(
                      texto: tr('Traducción'),
                      activo: _conTraduccion,
                      onCambio: (si) => setState(() => _conTraduccion = si),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final (i, l) in widget.dialogo.indexed)
                  _Globo(
                    linea: l,
                    aLaIzquierda: _esPrimera(widget.dialogo, l),
                    conNombre: i == 0 || widget.dialogo[i - 1].quien != l.quien,
                    conPinyin: _conPinyin,
                    conTraduccion: _conTraduccion,
                    marcado: _sonando == i,
                    onTap: () => _oir([i]),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: widget.onSiguiente,
              child: Text(tr('Siguiente'), style: const TextStyle(fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }
}

class TarjetaDecir extends StatefulWidget {
  const TarjetaDecir({
    super.key,
    required this.dialogo,
    required this.papel,
    required this.onDicha,
    required this.onSiguiente,
  });

  final List<OracionCamino> dialogo;

  /// A quién le toca decir (null: todas las líneas).
  final String? papel;

  /// Dijiste una línea tuya.
  final ValueChanged<OracionCamino> onDicha;
  final VoidCallback onSiguiente;

  @override
  State<TarjetaDecir> createState() => _TarjetaDecirState();
}

class _TarjetaDecirState extends State<TarjetaDecir> {
  /// La línea que va (todas las de antes ya se ven).
  int _i = 0;

  /// En tu línea: ya la dijiste y puedes compararla.
  bool _comparada = false;

  /// Suena una línea que no estás comparando.
  bool _sonando = false;

  /// Tu voz en esta línea y la nativa. En una frase se hacen pausas: se espera
  /// más que con una palabra.
  late final Comparador _comparador = Comparador(
    nativa: ({bool lento = false}) => _decir(widget.dialogo, widget.dialogo[_i], lento: lento),
    alGrabar: () {
      _dicha();
      _comparador.oir(const [QueSuena.tuya, QueSuena.nativa]);
    },
    frase: () => (widget.dialogo[_i].chino, widget.dialogo[_i].silabas),
    pausa: const Duration(milliseconds: 1300),
  );

  Grabador get _grabador => _comparador.grabador;

  bool get _termino => _i >= widget.dialogo.length;

  bool _mia(int i) => widget.papel == null || widget.dialogo[i].quien == widget.papel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seguir());
  }

  @override
  void dispose() {
    _comparador.dispose();
    super.dispose();
  }

  Future<void> _suena(int i) async {
    await _comparador.callar();
    if (!mounted) return;
    setState(() => _sonando = true);
    await _decir(widget.dialogo, widget.dialogo[i]);
    if (mounted) setState(() => _sonando = false);
  }

  /// Tocaste una línea: suena, y si te estabas grabando, eso se tira.
  Future<void> _tocarLinea(int i) async {
    if (i == _i && _comparada) return _comparador.oir(const [QueSuena.nativa]);
    await _grabador.descartar();
    await _suena(i);
  }

  /// La otra persona habla sola hasta que te toca.
  Future<void> _seguir() async {
    while (mounted && !_termino && !_mia(_i)) {
      await _suena(_i);
      if (!mounted) return;
      setState(() => _i++);
    }
  }

  void _dicha() {
    if (_comparada) return;
    widget.onDicha(widget.dialogo[_i]);
    setState(() => _comparada = true);
  }

  void _comparar() {
    if (_comparada) return;
    // Aún te estaba grabando: aquí termina, y sigue en alGrabar.
    if (_grabador.grabando) {
      _grabador.terminar();
      return;
    }
    _dicha();
    _comparador.oir(const [QueSuena.nativa]);
  }

  Future<void> _otraVez() {
    setState(() => _comparada = false);
    return _comparador.nueva();
  }

  Future<void> _siguiente() async {
    if (!_comparada) return; // un segundo toque se saltaría una línea
    setState(() {
      _i++;
      _comparada = false;
    });
    await _comparador.nueva();
    await _seguir();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final nombre = widget.dialogo.where((l) => l.quien == widget.papel).firstOrNull;
    final meToca = !_termino && _mia(_i);
    return Column(
      children: [
        const SizedBox(height: 10),
        Text(
          nombre == null
              ? tr('Di cada línea en voz alta')
              : tr('Hablas tú por {0} ({1})', [nombre.quien, nombre.quienPinyin]),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        Expanded(
          child: SingleChildScrollView(
            // Se queda siempre abajo, donde va la conversación.
            reverse: true,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              children: [
                for (var i = 0; i <= _i && i < widget.dialogo.length; i++)
                  _Globo(
                    linea: widget.dialogo[i],
                    aLaIzquierda: !_mia(i),
                    conNombre: i == 0 || widget.dialogo[i - 1].quien != widget.dialogo[i].quien,
                    conPinyin: _mia(i),
                    conTraduccion: true,
                    marcado: i == _i,
                    onTap: _sonando ? null : () => _tocarLinea(i),
                  ),
              ],
            ),
          ),
        ),
        AvisoMicrofono(grabador: _grabador),
        SizedBox(
          height: 24,
          child: ListenableBuilder(
            listenable: _grabador,
            builder: (context, _) => Text(
              _termino || !meToca
                  ? ''
                  : _grabador.grabando
                      ? tr('Te escucho…')
                      : (_comparada ? tr('¿Sonó parecido?') : tr('Te toca: dila en voz alta')),
              style: TextStyle(fontSize: 14, color: c.suave),
            ),
          ),
        ),
        if (_comparada)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Column(
              children: [
                PanelOido(comparador: _comparador),
                PanelComparar(comparador: _comparador, modelo: tr('Modelo')),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            height: 50,
            child: Row(
              children: [
                if (_termino)
                  Expanded(child: _boton(tr('Siguiente'), widget.onSiguiente))
                else if (_comparada) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _otraVez,
                      child: Text(tr('Otra vez'), style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: _boton(tr('Sí, seguir'), _siguiente)),
                ] else ...[
                  if (meToca)
                    ListenableBuilder(
                      listenable: _grabador,
                      builder: (context, _) => IconButton.outlined(
                        tooltip: _grabador.grabando ? tr('Terminar de grabar') : tr('Grabar tu voz'),
                        onPressed: _grabador.tocar,
                        iconSize: 24,
                        padding: const EdgeInsets.all(12),
                        icon: Icon(_grabador.grabando ? Icons.stop_rounded : Icons.mic_rounded,
                            color: _grabador.grabando ? c.acento : c.tinta),
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(child: _boton(tr('Ya la dije: comparar'), meToca ? _comparar : null)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _boton(String texto, VoidCallback? onTap) => SizedBox(
        height: 50,
        child: FilledButton(onPressed: onTap, child: Text(texto, style: const TextStyle(fontSize: 16))),
      );
}

/// Una línea del diálogo. Al tocarla, suena.
class _Globo extends StatelessWidget {
  const _Globo({
    required this.linea,
    required this.aLaIzquierda,
    required this.conNombre,
    required this.conPinyin,
    required this.conTraduccion,
    required this.marcado,
    required this.onTap,
  });

  final OracionCamino linea;
  final bool aLaIzquierda, conNombre, conPinyin, conTraduccion, marcado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    const r = Radius.circular(18), esquina = Radius.circular(5);
    return Align(
      alignment: aLaIzquierda ? Alignment.centerLeft : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.84,
        child: Column(
          crossAxisAlignment: aLaIzquierda ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            if (conNombre && linea.quien.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 3),
                child: Text('${linea.quien} · ${linea.quienPinyin}', style: TextStyle(fontSize: 12.5, color: c.suave)),
              )
            else
              const SizedBox(height: 6),
            Material(
              color: marcado ? Color.alphaBlend(c.sonando, c.tarjeta) : c.tarjeta,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: c.bordeLienzo),
                borderRadius: BorderRadius.only(
                  topLeft: aLaIzquierda ? esquina : r,
                  topRight: aLaIzquierda ? r : esquina,
                  bottomLeft: r,
                  bottomRight: r,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(linea.chino, style: const TextStyle(fontSize: 21, height: 1.3)),
                      if (conPinyin) Text(linea.pinyin, style: TextStyle(fontSize: 14, color: c.suave)),
                      if (conTraduccion)
                        Text(linea.traduccion, style: TextStyle(fontSize: 14, color: c.suave, height: 1.3)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un botón para ver u ocultar algo (pinyin, traducción).
class InterruptorTexto extends StatelessWidget {
  const InterruptorTexto({super.key, required this.texto, required this.activo, required this.onCambio});

  final String texto;
  final bool activo;
  final ValueChanged<bool> onCambio;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return FilterChip(
      label: Text(texto),
      selected: activo,
      showCheckmark: false,
      labelStyle: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: activo ? c.textoBoton : c.tinta),
      selectedColor: c.boton,
      backgroundColor: c.tarjeta,
      side: BorderSide(color: activo ? c.boton : c.bordeLienzo),
      onSelected: onCambio,
    );
  }
}
