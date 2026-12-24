// ─────────────────────────────────────────────────────────────────────────────
// pantalla_temas.dart — «HSK 7-9, por temas»: de qué quieres leer
//
// A ese nivel ya no hay un camino igual para todos: cada quien necesita un
// chino distinto. Aquí están los 29 temas del temario en sus cinco grupos;
// cada uno trae textos cortos (pantalla_libro.dart y pantalla_lectura.dart, las
// mismas de los libros). También se llega desde el final del camino.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_vidrio.dart';
import 'pantalla_libro.dart';

/// Cómo se llama cada grupo de temas (1-5; ver herramientas_datos/temas.py).
String nombreDeGrupo(int grupo) => switch (grupo) {
      1 => tr('La vida de las personas'),
      2 => tr('El país y la sociedad'),
      3 => tr('Cultura y tradiciones'),
      4 => tr('Naturaleza y medio ambiente'),
      _ => tr('Ciencia y tecnología'),
    };

class PantallaTemas extends StatefulWidget {
  const PantallaTemas({super.key});

  @override
  State<PantallaTemas> createState() => _PantallaTemasState();
}

class _PantallaTemasState extends State<PantallaTemas> {
  List<Libro>? _temas;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    final temas = await DatosApp.de(context).temas();
    if (mounted) setState(() => _temas = temas);
  }

  Future<void> _abrir(Libro tema) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PantallaLibro(libro: tema)));
    _cargar(); // al volver, actualizar lo leído
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final temas = _temas;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: tr('Textos por temas'), subtitulo: nombreDeNivel(7)),
        body: temas == null
            ? Center(child: CircularProgressIndicator(color: c.icono))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                    child: Text(
                      tr('A este nivel cada quien necesita un chino distinto. Empieza por lo que te interesa: no hay orden.'),
                      style: TextStyle(fontSize: 13, color: c.suave, height: 1.35),
                    ),
                  ),
                  for (final (i, t) in temas.indexed) ...[
                    if (i == 0 || temas[i - 1].grupo != t.grupo)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                        child: Semantics(
                          header: true,
                          child: Text(nombreDeGrupo(t.grupo),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    _TarjetaTema(tema: t, onTap: () => _abrir(t)),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
      ),
    );
  }
}

class _TarjetaTema extends StatelessWidget {
  const _TarjetaTema({required this.tema, required this.onTap});

  final Libro tema;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return TarjetaVidrio(
      onTap: onTap,
      relleno: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(tema.caracter,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tema.traducido, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(tema.titulo, style: TextStyle(fontSize: 13, color: c.suave)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (tema.terminado)
            Icon(Icons.check, size: 20, color: c.suave, semanticLabel: tr('Terminado'))
          else
            Text('${tema.capitulosLeidos}/${tema.capitulos}', style: TextStyle(fontSize: 13, color: c.tenue)),
        ],
      ),
    );
  }
}
