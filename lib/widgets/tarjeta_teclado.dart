// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_teclado.dart — Oír una oración y escribirla con el teclado
//
// Suena la oración y se ve lo que quiere decir; se escribe en chino con el
// teclado del teléfono (pinyin y elegir los caracteres, como se escribe hoy en
// día y como pide el examen). Los signos no cuentan.
//
// Sin teclado chino no se escribe nada: el aviso dice cómo ponerlo y deja
// hacerla con fichas ([onConFichas]).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../datos/frases.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'ejercicio.dart';
import 'tarjeta_frase.dart' show SolucionFrase;

class TarjetaTeclado extends StatefulWidget {
  const TarjetaTeclado({
    super.key,
    required this.frase,
    required this.onContestada,
    required this.onSiguiente,
    required this.onConFichas,
    this.textoSiguiente,
  });

  final Oracion frase;
  final void Function(bool bien, String escrito, int duracionMs) onContestada;
  final VoidCallback onSiguiente;

  /// No tiene teclado chino: esta y las que siguen, con fichas.
  final VoidCallback onConFichas;

  /// Texto del botón para seguir (null: «Siguiente»).
  final String? textoSiguiente;

  @override
  State<TarjetaTeclado> createState() => _TarjetaTecladoState();
}

class _TarjetaTecladoState extends State<TarjetaTeclado> {
  final _texto = TextEditingController();
  final Stopwatch _cronometro = Stopwatch()..start();
  bool _sonando = false;
  bool? _resultado;

  /// Escribió con letras: falta cambiar de teclado.
  bool _enLetras = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _escuchar();
    });
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _escuchar({bool lento = false}) async {
    setState(() => _sonando = true);
    await Voz.decir(widget.frase.chino,
        pinyin: widget.frase.silabas, rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  void _comprobar() {
    if (_resultado != null) return;
    final escrito = ArmarFrase.soloChino(_texto.text);
    if (escrito.isEmpty) {
      setState(() => _enLetras = _texto.text.trim().isNotEmpty);
      return;
    }
    final bien = ArmarFrase.bienTecleada(widget.frase, escrito);
    FocusScope.of(context).unfocus();
    setState(() => _resultado = bien);
    widget.onContestada(bien, escrito, _cronometro.elapsedMilliseconds);
    _escuchar();
  }

  Future<void> _sinTeclado() async {
    final conFichas = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _AyudaTeclado(),
    );
    if (mounted && conFichas == true) widget.onConFichas();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final resultado = _resultado;
    OutlineInputBorder borde(Color color, double ancho) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: color, width: ancho));
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              children: [
                BotonEscuchar(
                    onEscuchar: _escuchar, onLento: () => _escuchar(lento: true), sonando: _sonando, tamano: 72),
                const SizedBox(height: 12),
                Text(widget.frase.traduccion,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                if (resultado == null) ...[
                  TextField(
                    controller: _texto,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: true,
                    textInputAction: TextInputAction.done,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, color: c.tinta),
                    cursorColor: c.acento,
                    onChanged: (_) => setState(() => _enLetras = false),
                    onEditingComplete: _comprobar,
                    decoration: InputDecoration(
                      hintText: tr('Escríbela en chino'),
                      hintStyle: TextStyle(fontSize: 17, color: c.tenue),
                      filled: true,
                      fillColor: c.tarjeta,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                      enabledBorder: borde(c.bordeLienzo, 1.2),
                      focusedBorder: borde(c.tinta, 1.6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_enLetras)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(tr('Eso está en letras: cambia a tu teclado chino.'),
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.mal)),
                    ),
                  TextButton(onPressed: _sinTeclado, child: Text(tr('¿No tienes teclado chino?'))),
                ] else ...[
                  Text(resultado ? tr('¡Así se escribe!') : tr('Se escribe así:'),
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: resultado ? ColoresRespuesta.bien(context) : ColoresRespuesta.mal(context))),
                  const SizedBox(height: 8),
                  SolucionFrase(frase: widget.frase),
                  if (!resultado) ...[
                    const SizedBox(height: 14),
                    Text(tr('Escribiste:'), style: TextStyle(fontSize: 13, color: c.suave)),
                    Text(ArmarFrase.soloChino(_texto.text),
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 22, color: c.suave)),
                  ],
                ],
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
              onPressed: resultado != null
                  ? widget.onSiguiente
                  : (_texto.text.trim().isEmpty ? null : _comprobar),
              child: Text(resultado != null ? widget.textoSiguiente ?? tr('Siguiente') : tr('Comprobar'),
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cómo se agrega el teclado. Devuelve true si prefiere seguir con fichas.
class _AyudaTeclado extends StatelessWidget {
  const _AyudaTeclado();

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final pasos = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS =>
        tr('En Ajustes, busca «Teclados», toca «Añadir nuevo teclado» y elige «Chino simplificado» con «Pinyin».'),
      TargetPlatform.android =>
        tr('En los ajustes del teclado (en Gboard, el engrane), abre «Idiomas», agrega «Chino (simplificado)» y elige «Pinyin».'),
      _ => tr('En los ajustes de idioma y teclado del sistema, agrega «Chino simplificado» con «Pinyin».'),
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Poner el teclado chino'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text(pasos, style: const TextStyle(fontSize: 16, height: 1.45)),
            const SizedBox(height: 8),
            Text(tr('Después, escribe el pinyin sin tonos y toca los caracteres que quieras. Los nombres pueden cambiar según tu teléfono.'),
                style: TextStyle(fontSize: 14, height: 1.4, color: c.suave)),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Entendido'))),
            const SizedBox(height: 4),
            TextButton(
                onPressed: () => Navigator.pop(context, true), child: Text(tr('Por ahora, con fichas'))),
          ],
        ),
      ),
    );
  }
}
