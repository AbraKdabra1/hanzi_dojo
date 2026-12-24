// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_escribir.dart — Una tarjeta para escribir un carácter
//
// Arriba: pinyin, significado, audio y «Más» (orden de trazos, ejemplos, el
//         radical, el nivel y cuántos trazos tiene).
// En medio: el lienzo donde lo escribes trazo por trazo.
// Abajo: al terminar, tus errores y los botones Difícil / Medio / Fácil
//        (el que sugiere la app va en el acento). Si es la primera vez que lo
//        ves, solo «Siguiente»: se copia sobre la silueta y se pregunta
//        después.
//
// La silueta la decide quien pone la tarjeta (conSiluetaPara): las primeras
// veces sí, y se quita sola. Si no lo recuerdas, «Ver la silueta».
//
// La usan pantalla_estudio.dart (escribir por nivel o radical) y
// pantalla_sesion.dart (la sesión del día). Cada tarjeta lleva su propia Key:
// así empieza limpia aunque se repita el mismo carácter.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../datos/resumen_beta.dart';
import '../datos/srs.dart';
import '../idioma.dart';
import '../screens/pantalla_familia_radical.dart';
import '../tema.dart';
import 'animacion_trazos.dart';
import 'boton_voz.dart';
import 'comunes.dart';
import 'lienzo_escritura.dart';
import 'simbolo.dart';

class TarjetaEscribir extends StatefulWidget {
  const TarjetaEscribir({
    super.key,
    required this.caracter,
    required this.conSilueta,
    required this.onCalificar,
    this.onConocido,
    this.radical,
    this.ajusteCaligrafico = true,
  });

  final Caracter caracter;

  /// Su radical, para «Más» (null: no se muestra).
  final Radical? radical;

  /// ¿Empieza con la silueta a la vista?
  final bool conSilueta;

  /// true: los trazos correctos se acomodan en su forma (Ajustes).
  final bool ajusteCaligrafico;

  /// Lo calificaste. Mientras guarda (el Future), los botones se desactivan:
  /// un doble toque no guarda dos veces la misma respuesta.
  final Future<void> Function(Calificacion c, DetallePractica detalle) onCalificar;

  /// No es null si es la primera vez que lo ves: en vez de calificarte, solo
  /// sigues.
  final VoidCallback? onConocido;

  @override
  State<TarjetaEscribir> createState() => TarjetaEscribirState();
}

class TarjetaEscribirState extends State<TarjetaEscribir> {
  final _claveLienzo = GlobalKey<LienzoEscrituraState>();

  // Los trazos se decodifican una vez por tarjeta, no en cada build.
  late final List<String> _trazosSvg = widget.caracter.trazosSvg;
  late final List<List<Offset>> _medianas = widget.caracter.medianas;
  late bool _conSilueta = widget.conSilueta;

  /// La viste en algún momento de esta tarjeta: ya no cuenta como de memoria.
  late bool _vioSilueta = widget.conSilueta;
  bool _completado = false;
  bool _guardando = false;
  int _errores = 0;

  /// Cuánto tardaste en terminar de escribirlo.
  Duration _escribio = Duration.zero;

  /// El último trazo que la app rechazó en esta tarjeta (para «¿Ese trazo
  /// estaba bien?») y si ya se avisó.
  TrazoReportado? _rechazo;
  bool _rechazoAvisado = false;

  /// Desde que apareció la tarjeta.
  final Stopwatch _cronometro = Stopwatch()..start();

  /// Borra lo escrito y empieza de nuevo (botón ↻ de la barra).
  void reiniciar() {
    _claveLienzo.currentState?.reiniciar();
    setState(() {
      _completado = false;
      _errores = 0;
      _rechazo = null;
      _rechazoAvisado = false;
    });
  }

  Future<void> _calificar(Calificacion c) async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final detalle = DetallePractica(
      duracion: _cronometro.elapsed,
      fallos: _claveLienzo.currentState?.fallos ?? const [],
      conSilueta: _vioSilueta,
    );
    try {
      await widget.onCalificar(c, detalle);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// «Más»: lo que sirve de vez en cuando, en una hoja, para que arriba del
  /// lienzo solo quede qué escribir.
  Future<void> _verMas(Caracter c) async {
    final r = widget.radical;
    final ver = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (contexto) => _HojaMas(
        caracter: c,
        filas: [
          FilaLista(
            hanzi: '笔',
            titulo: tr('Orden de trazos'),
            detalle: tr('Míralo dibujarse'),
            onTap: () => Navigator.pop(
              contexto,
              () => mostrarOrdenDeTrazos(context, caracter: c.caracter, trazosSvg: _trazosSvg, medianas: _medianas),
            ),
          ),
          FilaLista(
            hanzi: '句',
            titulo: tr('Ejemplos'),
            detalle: tr('Oraciones con este carácter'),
            onTap: () => Navigator.pop(contexto, () => _verEjemplos(c)),
          ),
          if (r != null)
            FilaLista(
              hanzi: '部',
              titulo: tr('Radical {0} {1}', [r.formaPrincipal, r.nombre]),
              detalle: tr('Los caracteres de su familia'),
              onTap: () => Navigator.pop(
                contexto,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaFamiliaRadical(numero: r.numero),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (mounted) ver?.call();
  }

  Future<void> _verEjemplos(Caracter c) async {
    final ejemplos = await DatosApp.de(context).ejemplos(c.id);
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _HojaEjemplos(caracter: c, ejemplos: ejemplos),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.caracter;
    return LayoutBuilder(builder: (context, r) {
      // Vertical: datos arriba, lienzo al centro, calificación abajo.
      if (r.maxWidth < r.maxHeight * 1.15) {
        return Column(
          children: [
            Expanded(flex: 3, child: _panelSuperior(c)),
            Expanded(flex: 6, child: _lienzo(c)),
            Expanded(flex: 2, child: _panelInferior()),
          ],
        );
      }
      // Horizontal (teléfono girado o tableta): el lienzo a la derecha, del
      // alto de la pantalla; datos y calificación a la izquierda.
      final lado = math.min(r.maxHeight, r.maxWidth * 0.55);
      return Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Expanded(child: Center(child: SingleChildScrollView(child: _panelSuperior(c)))),
                SizedBox(height: 120, child: _panelInferior()),
              ],
            ),
          ),
          SizedBox(width: lado, child: _lienzo(c)),
        ],
      );
    });
  }

  // ── Panel superior: qué carácter escribir ────────────────────────────────

  Widget _panelSuperior(Caracter c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PinyinColoreado(caracter: c),
          const SizedBox(height: 6),
          TextoSignificado(caracter: c, maxLineas: 2),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BotonVoz(texto: c.caracter, pinyin: [c.pinyin]),
              const SizedBox(width: 10),
              _BotonMas(onTap: () => _verMas(c)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Lienzo ───────────────────────────────────────────────────────────────

  Widget _lienzo(Caracter c) {
    final colores = context.colores;
    // El margen va FUERA del AspectRatio: así el lienzo queda exactamente
    // cuadrado y la cuadrícula 米 coincide con el centro del carácter.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: colores.lienzo,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colores.bordeLienzo, width: 1.5),
              boxShadow: [BoxShadow(color: colores.sombra, blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: LienzoEscritura(
                key: _claveLienzo,
                caracter: c.caracter,
                trazosSvg: _trazosSvg,
                medianas: _medianas,
                conSilueta: _conSilueta,
                ajusteCaligrafico: widget.ajusteCaligrafico,
                onCompletado: (errores) => setState(() {
                  _completado = true;
                  _errores = errores;
                  _escribio = _cronometro.elapsed;
                }),
                onTrazoRechazado: (indice, alReves, puntos) => setState(() {
                  _rechazo = TrazoReportado(
                    caracter: c.caracter,
                    indice: indice,
                    alReves: alReves,
                    conSilueta: _conSilueta,
                    momento: DateTime.now(),
                    puntos: TrazoReportado.simplificar(puntos),
                  );
                  _rechazoAvisado = false;
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Panel inferior: calificación ─────────────────────────────────────────

  /// «¿Ese trazo estaba bien?»: se guarda para el resumen de la beta.
  Future<void> _avisarTrazo() async {
    final trazo = _rechazo;
    if (trazo == null || _rechazoAvisado) return;
    setState(() => _rechazoAvisado = true);
    final aviso = ScaffoldMessenger.of(context);
    await DatosApp.de(context).reportarTrazo(trazo);
    aviso.showSnackBar(SnackBar(
      content: Text(tr('¡Gracias! Lo anotamos para revisarlo. Va en tu resumen (Ajustes → Enviar mi opinión).')),
    ));
  }

  Widget _botonAvisarTrazo(String texto) => TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          foregroundColor: context.colores.suave,
        ),
        icon: const Icon(Icons.flag_outlined, size: 16),
        label: Text(texto, style: const TextStyle(fontSize: 13)),
        onPressed: _avisarTrazo,
      );

  Widget _panelInferior() {
    final colores = context.colores;
    final puedeAvisar = _rechazo != null && !_rechazoAvisado;
    if (!_completado) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_conSilueta)
              Text(
                widget.onConocido == null
                    ? tr('Escribe el carácter trazo por trazo')
                    : tr('Nuevo: escríbelo sobre la silueta'),
                style: TextStyle(color: colores.suave, fontSize: 15),
              )
            else ...[
              Text(tr('Escríbelo de memoria'), style: TextStyle(color: colores.suave, fontSize: 15)),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  foregroundColor: colores.tinta,
                ),
                onPressed: () => setState(() {
                  _conSilueta = true;
                  _vioSilueta = true;
                }),
                child: Text(tr('No lo recuerdo: ver la silueta'), style: const TextStyle(fontSize: 13)),
              ),
            ],
            if (puedeAvisar) ...[
              const SizedBox(height: 6),
              _botonAvisarTrazo(tr('¿Ese trazo estaba bien? Avísanos')),
            ],
          ],
        ),
      );
    }
    // Si tuviste que ver la silueta, no lo recordabas.
    final sugerida = _vioSilueta && !widget.conSilueta
        ? Calificacion.dificil
        : Calificacion.sugerida(_errores,
            trazos: _medianas.length, duracion: _escribio, conSilueta: widget.conSilueta);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(
              _errores == 0 ? tr('Sin errores') : (_errores == 1 ? tr('1 error de trazo') : tr('{0} errores de trazo', [_errores])),
              style: TextStyle(fontSize: 13, color: colores.suave),
            ),
            if (puedeAvisar) _botonAvisarTrazo(tr('¿Alguno estaba bien?')),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.onConocido != null)
          SizedBox(
            height: 48,
            child: FilledButton(onPressed: widget.onConocido, child: Text(tr('Siguiente'))),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final cal in Calificacion.values) ...[
                  if (cal != Calificacion.values.first) const SizedBox(width: 14),
                  Expanded(
                    child: _BotonCalificacion(
                      calificacion: cal,
                      resaltado: cal == sugerida,
                      onTap: _guardando ? null : () => _calificar(cal),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// ─── Piezas de la pantalla ───────────────────────────────────────────────────

/// «Más», del mismo alto y forma que el botón de sonido.
class _BotonMas extends StatelessWidget {
  const _BotonMas({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Material(
      color: c.separador,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.bordeTarjeta, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('Más'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.tinta)),
                const SizedBox(width: 4),
                Icon(Icons.expand_more_rounded, size: 18, color: c.icono),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La hoja de «Más»: el carácter con su nivel y sus trazos, y qué ver de él.
class _HojaMas extends StatelessWidget {
  const _HojaMas({required this.caracter, required this.filas});

  final Caracter caracter;
  final List<Widget> filas;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final datos = [
      tr('{0} trazos', [caracter.numTrazos]),
      if (caracter.nivelEscritura != null) tr('escritura oficial'),
    ].join(' · ');
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Row(
                children: [
                  Text(caracter.caracter, style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 12),
                  EtiquetaNivel(nivel: caracter.nivelHsk),
                  const SizedBox(width: 8),
                  Expanded(child: Text(datos, style: TextStyle(fontSize: 13, color: c.suave))),
                ],
              ),
            ),
            Divider(height: 1, color: c.separador),
            ListaFilas(filas: filas),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _BotonCalificacion extends StatelessWidget {
  const _BotonCalificacion({
    required this.calificacion,
    required this.resaltado,
    required this.onTap,
  });

  final Calificacion calificacion;

  /// La que sugiere la app: va en el acento.
  final bool resaltado;

  /// null = desactivado (mientras se guarda la respuesta anterior).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return AnimatedScale(
      scale: resaltado ? 1.08 : 1.0,
      duration: const Duration(milliseconds: 200),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: resaltado ? c.acento : c.tarjeta,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: resaltado ? c.acento : c.bordeLienzo, width: 1.2),
          ),
        ),
        onPressed: onTap,
        // Con letra grande se encoge en vez de salirse.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(calificacion.etiqueta,
              style: TextStyle(color: resaltado ? c.textoAcento : c.tinta, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// Hoja inferior con las oraciones de ejemplo.
class _HojaEjemplos extends StatelessWidget {
  const _HojaEjemplos({required this.caracter, required this.ejemplos});

  final Caracter caracter;
  final List<Ejemplo> ejemplos;

  @override
  Widget build(BuildContext context) {
    final colores = context.colores;
    return Container(
      decoration: BoxDecoration(
        color: colores.hoja,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: colores.tenue, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Text(caracter.caracter, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w400)),
                const SizedBox(width: 12),
                Text(tr('Ejemplos'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const Divider(height: 1),
          if (ejemplos.isEmpty)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Text(tr('Aún no hay ejemplos para este carácter.'),
                  textAlign: TextAlign.center, style: TextStyle(color: colores.tenue)),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                itemCount: ejemplos.length,
                separatorBuilder: (_, _) => Divider(height: 20, color: colores.separador),
                itemBuilder: (_, i) => _FilaEjemplo(ejemplo: ejemplos[i], resaltar: caracter.caracter),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilaEjemplo extends StatelessWidget {
  const _FilaEjemplo({required this.ejemplo, required this.resaltar});

  final Ejemplo ejemplo;

  /// Carácter que se resalta en la oración.
  final String resaltar;

  @override
  Widget build(BuildContext context) {
    final esEspanol = ejemplo.traduccionEnIdioma;
    final colores = context.colores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                for (final ch in ejemplo.chino.split(''))
                  TextSpan(
                    text: ch,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: ch == resaltar ? FontWeight.w700 : FontWeight.w400,
                      color: ch == resaltar ? colores.acento : colores.tinta,
                    ),
                  ),
              ])),
            ),
            BotonVoz(texto: ejemplo.chino, pinyinPorPalabras: ejemplo.pinyin, tamano: 16),
          ],
        ),
        const SizedBox(height: 2),
        Text(ejemplo.pinyin, style: TextStyle(fontSize: 13, color: colores.tenue)),
        const SizedBox(height: 4),
        Text(
          esEspanol ? ejemplo.traduccion : tr('EN  {0}', [ejemplo.traduccion]),
          style: TextStyle(
            fontSize: 14,
            fontStyle: esEspanol ? FontStyle.normal : FontStyle.italic,
            color: colores.tinta,
          ),
        ),
      ],
    );
  }
}
