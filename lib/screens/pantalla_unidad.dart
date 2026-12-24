// ─────────────────────────────────────────────────────────────────────────────
// pantalla_unidad.dart — Una unidad del camino
//
// Qué podrás hacer al terminarla, sus seis pasos (se pueden hacer en el orden
// que quieras; el que sigue va marcado) y, debajo, sus palabras y su
// gramática para consultarlas. Si ya sabes todo, su prueba la abre de una vez.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/datos_app.dart';
import '../datos/practica.dart';
import '../datos/repositorio_camino.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/boton_continuar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/simbolo.dart';
import '../widgets/tarjeta_gramatica.dart';
import '../widgets/tarjeta_vidrio.dart';
import 'pantalla_paso.dart';
import 'pantalla_sesion.dart';

class PantallaUnidad extends StatefulWidget {
  const PantallaUnidad({super.key, required this.unidad});

  /// Como estaba al abrirla (aquí se vuelve a leer su avance).
  final Unidad unidad;

  @override
  State<PantallaUnidad> createState() => _PantallaUnidadState();
}

class _PantallaUnidadState extends State<PantallaUnidad> {
  late Unidad _unidad = widget.unidad;
  ContenidoUnidad? _contenido;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  @override
  void dispose() {
    Voz.detener();
    super.dispose();
  }

  Future<void> _cargar() async {
    final repo = DatosApp.de(context);
    final contenido = await repo.contenidoDeUnidad(_unidad.id);
    final camino = await repo.camino();
    if (!mounted) return;
    setState(() {
      _contenido = contenido;
      _unidad = camino.unidades.firstWhere((u) => u.id == _unidad.id);
    });
  }

  Future<void> _ir(Widget pantalla) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));
    if (mounted) await _cargar();
  }

  void _paso(PasoUnidad p) => _ir(PantallaPaso(unidad: _unidad, paso: p));

  Future<void> _repasar() async {
    final plan = await DatosApp.de(context).repasoDeUnidad(_unidad.id);
    if (mounted) await _ir(PantallaSesion(plan: plan));
  }

  void _verGramatica(PuntoGramatica g) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: VistaGramatica(punto: g),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final u = _unidad;
    final contenido = _contenido;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(titulo: u.titulo, subtitulo: tr('HSK {0} · unidad {1}', [u.nivel, u.numero])),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
              child: Column(
                children: [
                  Simbolo(u.caracter, tamano: 72),
                  const SizedBox(height: 12),
                  Text(tr('Al terminar podrás:'), style: TextStyle(fontSize: 13, color: c.suave)),
                  const SizedBox(height: 2),
                  Text(u.meta,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.35)),
                ],
              ),
            ),
            if (u.olvidandose)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: BotonContinuar(
                  titulo: tr('Repasar sus palabras'),
                  detalle: tr('Se le cayó un pétalo: las estás olvidando'),
                  pendiente: true,
                  onTap: _repasar,
                ),
              ),
            TarjetaFilas(
              filas: [
                for (final p in PasoUnidad.values)
                  FilaLista(
                    hanzi: p.hanzi,
                    titulo: p.nombre,
                    detalle: p.detalle,
                    sigue: !u.abierta && p == u.siguiente,
                    hecho: u.hecho(p),
                    onTap: () => _paso(p),
                  ),
              ],
            ),
            if (!u.abierta && u.pasos == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: TextButton(
                  onPressed: () => _paso(PasoUnidad.prueba),
                  child: Text(tr('¿Ya lo sabes? Haz la prueba y salta la unidad'),
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                ),
              ),
            if (contenido != null) ...[
              _Titulo(tr('Palabras')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TarjetaVidrio(
                  relleno: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [for (final p in contenido.palabras) _RenglonPalabra(p)]),
                ),
              ),
              _Titulo(tr('Gramática')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TarjetaVidrio(
                  relleno: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      for (final g in contenido.gramatica)
                        InkWell(
                          onTap: () => _verGramatica(g),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(g.estructura, style: const TextStyle(fontSize: 17)),
                                      Text(g.titulo, style: TextStyle(fontSize: 13, color: c.suave)),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded, color: c.tenue),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
        child: Text(texto,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.colores.suave)),
      );
}

/// Una palabra con su pinyin y su glosa; al tocarla, suena.
class _RenglonPalabra extends StatelessWidget {
  const _RenglonPalabra(this.palabra);

  final Palabra palabra;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return InkWell(
      onTap: () => Voz.decir(palabra.palabra, pinyin: palabra.pinyinPorCaracter),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 88, child: Text(palabra.palabra, style: const TextStyle(fontSize: 21))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(palabra.breve, style: const TextStyle(fontSize: 15)),
                  Text(palabra.pinyin, style: TextStyle(fontSize: 13, color: c.suave)),
                ],
              ),
            ),
            Icon(Icons.volume_up_outlined, size: 19, color: c.tenue),
          ],
        ),
      ),
    );
  }
}
