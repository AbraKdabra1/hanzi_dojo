// ─────────────────────────────────────────────────────────────────────────────
// pantalla_guiones.dart — «Practica con alguien»: guiones para dos personas
//
// La app enseña palabras, tonos y gramática, pero platicar con soltura se
// aprende platicando. Al terminar cada nivel hay dos situaciones para hablar
// con otra persona:
//   · PantallaGuiones → las del nivel, y cómo se hace.
//   · PantallaGuion   → cada quien elige un papel y ve solo lo suyo: qué tiene
//     que lograr y unas frases por si se atora. Con un solo teléfono, se pasa.
// Se marca a mano: la app no escucha ni califica. Se llega desde el camino y
// desde Repasar. Los guiones están en herramientas_datos/fuentes/camino/.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/repositorio_camino.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/simbolo.dart';
import '../widgets/tarjeta_vidrio.dart';
import '../widgets/velocidad_voz.dart';

class PantallaGuiones extends StatefulWidget {
  const PantallaGuiones({super.key, required this.nivel});

  final int nivel;

  /// De HSK 7 en adelante el camino son textos, sin guiones.
  static const ultimoNivel = 6;

  @override
  State<PantallaGuiones> createState() => _PantallaGuionesState();
}

class _PantallaGuionesState extends State<PantallaGuiones> {
  List<Guion>? _guiones;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final guiones = await DatosApp.de(context).guiones(widget.nivel);
    if (mounted) setState(() => _guiones = guiones);
  }

  Future<void> _abrir(Guion guion) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PantallaGuion(guion: guion)));
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final guiones = _guiones;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Practica con alguien'), subtitulo: 'HSK ${widget.nivel}'),
        body: guiones == null
            ? Center(child: CircularProgressIndicator(color: c.icono))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                    child: Text(
                      tr('Ninguna app, tampoco esta, te da soltura para platicar: eso se logra hablando con personas. Busca a un compañero, un maestro o alguien que quiera intercambiar idiomas.'),
                      style: TextStyle(fontSize: 14, color: c.suave, height: 1.4),
                    ),
                  ),
                  TarjetaFilas(margen: 0, filas: [
                    for (final g in guiones)
                      FilaLista(
                        hanzi: g.caracter,
                        titulo: g.titulo,
                        detalle: g.escena,
                        renglones: 3,
                        hecho: g.practicado,
                        onTap: () => _abrir(g),
                      ),
                  ]),
                  const SizedBox(height: 20),
                  TarjetaVidrio(
                    relleno: const EdgeInsets.all(16),
                    child: _Pasos([
                      tr('Cada quien elige un papel y lee solo el suyo: el otro sabe cosas que tú no.'),
                      tr('Hablen sin leer. Las frases son por si te atoras, no un diálogo para recitar.'),
                      tr('Al terminar, cambien de papel y háganlo otra vez.'),
                    ]),
                  ),
                ],
              ),
      ),
    );
  }
}

class PantallaGuion extends StatefulWidget {
  const PantallaGuion({super.key, required this.guion});

  final Guion guion;

  @override
  State<PantallaGuion> createState() => _PantallaGuionState();
}

class _PantallaGuionState extends State<PantallaGuion> {
  /// null hasta que se elige: así nadie ve lo del otro.
  int? _papel;

  Future<void> _terminar() async {
    await DatosApp.de(context).marcarGuion(widget.guion.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final guion = widget.guion;
    final papel = _papel == null ? null : guion.papeles[_papel!];
    Widget encabezado(String texto) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Semantics(
            header: true,
            child: Text(texto, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.suave)),
          ),
        );
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: guion.titulo,
          subtitulo: 'HSK ${guion.nivel}',
          acciones: const [BotonVelocidad(), SizedBox(width: 8)],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(guion.escena, style: const TextStyle(fontSize: 17, height: 1.4)),
            ),
            encabezado(papel == null ? tr('Elige tu papel') : tr('Tu papel')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, p) in guion.papeles.indexed)
                  ChoiceChip(
                    label: Text(p.quien),
                    selected: i == _papel,
                    showCheckmark: false,
                    labelStyle:
                        TextStyle(fontWeight: FontWeight.w600, color: i == _papel ? c.textoBoton : c.tinta),
                    selectedColor: c.boton,
                    backgroundColor: c.tarjeta,
                    side: BorderSide(color: i == _papel ? c.boton : c.bordeLienzo),
                    onSelected: (_) => setState(() => _papel = i),
                  ),
              ],
            ),
            if (papel != null) ...[
              encabezado(tr('Lo que tienes que hacer')),
              TarjetaVidrio(relleno: const EdgeInsets.all(16), child: _Pasos(papel.metas)),
              encabezado(tr('Por si te atoras')),
              for (final f in papel.frases) _Frase(frase: f),
              const SizedBox(height: 16),
              Center(
                child: FilledButton.icon(
                  onPressed: _terminar,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tr('Ya lo practicamos')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Una lista corta, numerada.
class _Pasos extends StatelessWidget {
  const _Pasos(this.textos);

  final List<String> textos;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, t) in textos.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${i + 1}.', style: TextStyle(fontSize: 15, height: 1.35, color: c.tenue)),
                const SizedBox(width: 10),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 15, height: 1.35))),
              ],
            ),
          ),
      ],
    );
  }
}

class _Frase extends StatelessWidget {
  const _Frase({required this.frase});

  final OracionCamino frase;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TarjetaVidrio(
        relleno: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(frase.chino, style: const TextStyle(fontSize: 20, height: 1.35)),
                  const SizedBox(height: 2),
                  Text(frase.pinyin, style: TextStyle(fontSize: 13, color: c.suave)),
                  const SizedBox(height: 4),
                  Text(frase.traduccion, style: const TextStyle(fontSize: 14, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                BotonVoz(texto: frase.chino, pinyin: frase.silabas),
                BotonReportar(
                    pequeno: true, donde: () => tr('Guion: {0} ({1})', [frase.chino, frase.pinyin])),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
