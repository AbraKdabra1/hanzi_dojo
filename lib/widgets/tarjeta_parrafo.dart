// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_parrafo.dart — Escribir un párrafo y compararlo con un modelo
//
// Primero se escribe: qué contar, algunas palabras que conviene usar (se marcan
// solas cuando aparecen) y cuántos caracteres llevas. Después se ve el tuyo
// junto al texto de la unidad, que habla de lo mismo, con tres cosas en qué
// fijarse. La app no lo califica ni dice que esté bien: no sabe hacerlo.
//
// Sin teclado chino se puede escribir en papel y comparar igual.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../datos/camino.dart';
import '../datos/frases.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'ejercicio.dart';
import 'tarjeta_dialogo.dart' show InterruptorTexto;
import 'tarjeta_lectura.dart' show TextoParaLeer;
import 'tarjeta_vidrio.dart';

class TarjetaParrafo extends StatefulWidget {
  const TarjetaParrafo({
    super.key,
    required this.parrafo,
    required this.modelo,
    required this.onGuardar,
    required this.onSiguiente,
    this.escrito = '',
    this.textoSiguiente,
  });

  final ParrafoCamino parrafo;
  final LecturaCamino modelo;

  /// Lo que habías escrito antes.
  final String escrito;
  final ValueChanged<String> onGuardar;
  final VoidCallback onSiguiente;

  /// Texto del botón para seguir (null: «Siguiente»).
  final String? textoSiguiente;

  @override
  State<TarjetaParrafo> createState() => _TarjetaParrafoState();
}

class _TarjetaParrafoState extends State<TarjetaParrafo> {
  late final _texto = TextEditingController(text: widget.escrito);
  late String _guardado = widget.escrito;
  bool _comparando = false;
  bool _sonando = false;
  bool _conTraduccion = false;

  @override
  void dispose() {
    _guardar(); // si te sales a medias, no se pierde
    if (_sonando) Voz.detener();
    _texto.dispose();
    super.dispose();
  }

  void _guardar() {
    final texto = _texto.text.trim();
    if (texto == _guardado) return;
    _guardado = texto;
    widget.onGuardar(texto);
  }

  void _comparar() {
    FocusScope.of(context).unfocus();
    _guardar();
    setState(() => _comparando = true);
  }

  Future<void> _oir({bool lento = false}) async {
    setState(() => _sonando = true);
    await Voz.leerResaltando(widget.modelo.chino,
        pinyin: widget.modelo.silabas, alSonar: (_, _) {}, rapidez: lento ? Voz.velocidadLenta : null);
    if (mounted) setState(() => _sonando = false);
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _texto.text.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Copiado'))));
  }

  @override
  Widget build(BuildContext context) {
    final vacio = ArmarFrase.soloChino(_texto.text).isEmpty;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(_comparando), // al comparar, desde arriba
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _comparando ? _comparacion(vacio) : _hoja(vacio),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: _comparando ? widget.onSiguiente : (vacio ? null : _comparar),
              child: Text(_comparando ? widget.textoSiguiente ?? tr('Siguiente') : tr('Comparar con un modelo'),
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _hoja(bool vacio) {
    final c = context.colores;
    final p = widget.parrafo;
    final usadas = p.usadas(_texto.text);
    OutlineInputBorder borde(Color color, double ancho) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: color, width: ancho));
    return [
      Text(p.consigna,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, height: 1.35, fontWeight: FontWeight.w600)),
      const SizedBox(height: 14),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [for (final w in p.palabras) _Sugerida(palabra: w, usada: usadas.contains(w))],
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _texto,
        autocorrect: false,
        minLines: 6,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        style: TextStyle(fontSize: 20, height: 1.5, color: c.tinta),
        cursorColor: c.acento,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: tr('Escribe aquí, en chino'),
          hintStyle: TextStyle(fontSize: 17, color: c.tenue),
          filled: true,
          fillColor: c.tarjeta,
          contentPadding: const EdgeInsets.all(16),
          enabledBorder: borde(c.bordeLienzo, 1.2),
          focusedBorder: borde(c.tinta, 1.6),
        ),
      ),
      const SizedBox(height: 6),
      Text(tr('Llevas {0} de unos {1} caracteres', [ArmarFrase.soloChino(_texto.text).length, p.largo]),
          textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.suave)),
      if (vacio) TextButton(onPressed: _comparar, child: Text(tr('Ya lo escribí en papel'))),
    ];
  }

  List<Widget> _comparacion(bool vacio) {
    final c = context.colores;
    final titulo = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.tinta);
    final suave = TextStyle(fontSize: 14, height: 1.4, color: c.suave);
    return [
      Text(tr('El tuyo'), style: titulo),
      const SizedBox(height: 6),
      if (vacio)
        Text(tr('Ten tu hoja a la mano.'), style: suave)
      else
        TarjetaVidrio(
          relleno: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: SelectableText(_texto.text.trim(), style: const TextStyle(fontSize: 20, height: 1.5)),
        ),
      Wrap(
        children: [
          TextButton(onPressed: () => setState(() => _comparando = false), child: Text(tr('Volver a escribir'))),
          if (!vacio) TextButton(onPressed: _copiar, child: Text(tr('Copiar'))),
        ],
      ),
      const SizedBox(height: 10),
      Text(tr('Un modelo: {0}', [widget.modelo.titulo]), style: titulo),
      const SizedBox(height: 6),
      TextoParaLeer(widget.modelo.chino),
      if (_conTraduccion) ...[
        const SizedBox(height: 8),
        Text(widget.modelo.traduccion, style: suave),
      ],
      const SizedBox(height: 10),
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          BotonEscuchar(onEscuchar: _oir, onLento: () => _oir(lento: true), sonando: _sonando, tamano: 52),
          InterruptorTexto(
              texto: tr('Traducción'),
              activo: _conTraduccion,
              onCambio: (si) => setState(() => _conTraduccion = si)),
        ],
      ),
      const SizedBox(height: 18),
      Text(tr('Fíjate en el tuyo'), style: titulo),
      const SizedBox(height: 6),
      for (final cosa in [
        tr('¿Cuenta lo que se pide?'),
        tr('¿Las oraciones se unen, como en el modelo?'),
        tr('¿Cada una termina con su signo?'),
      ])
        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(cosa, style: const TextStyle(fontSize: 16))),
      const SizedBox(height: 10),
      Text(tr('La app no califica párrafos. Si puedes, enséñaselo a alguien que hable chino.'), style: suave),
    ];
  }
}

/// Una palabra que conviene usar; con su marca cuando ya está en el texto.
class _Sugerida extends StatelessWidget {
  const _Sugerida({required this.palabra, required this.usada});

  final String palabra;
  final bool usada;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Semantics(
      label: usada ? tr('{0}, ya la usaste', [palabra]) : palabra,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: usada ? c.sonando : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: usada ? c.tinta : c.bordeLienzo),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (usada) ...[Icon(Icons.check_rounded, size: 16, color: c.tinta), const SizedBox(width: 4)],
              Text(palabra, style: const TextStyle(fontSize: 18)),
            ],
          ),
        ),
      ),
    );
  }
}
