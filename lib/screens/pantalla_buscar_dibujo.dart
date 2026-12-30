// ─────────────────────────────────────────────────────────────────────────────
// pantalla_buscar_dibujo.dart — Buscar un carácter dibujándolo (fase 7)
//
// Dibujas el carácter en el cuadro (de preferencia en su orden de trazos) y,
// con cada trazo, abajo aparecen los caracteres HSK más parecidos. Al tocar
// uno se abre su ficha (significado, nivel, practicar su escritura).
//
// Funciona sin internet: compara tu dibujo con las medianas de make-me-a-hanzi
// (helpers/reconocedor.dart; el cuadro, en widgets/lienzo_libre.dart).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../helpers/reconocedor.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/lienzo_libre.dart';
import '../widgets/texto_lectura.dart';

class PantallaBuscarDibujo extends StatefulWidget {
  const PantallaBuscarDibujo({super.key});

  @override
  State<PantallaBuscarDibujo> createState() => _PantallaBuscarDibujoState();
}

class _PantallaBuscarDibujoState extends State<PantallaBuscarDibujo> {
  final _trazos = TrazosLibres();
  List<ModeloTrazos>? _modelos;
  List<String> _candidatos = const [];
  Map<String, String> _pinyin = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repo = DatosApp.de(context);
      final modelos = await ModelosReconocimiento.de(repo);
      final pinyin = await repo.pinyinHsk();
      if (mounted) {
        setState(() {
          _modelos = modelos;
          _pinyin = pinyin;
        });
        _buscar();
      }
    });
  }

  @override
  void dispose() {
    _trazos.dispose();
    super.dispose();
  }

  void _buscar() {
    final modelos = _modelos;
    if (modelos == null) return;
    setState(() => _candidatos = Reconocedor.buscar(_trazos.lista, modelos));
  }

  void _deshacer() {
    _trazos.deshacer();
    _buscar();
  }

  void _borrar() {
    _trazos.borrar();
    _buscar();
  }

  void _abrir(String caracter) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => FichaCaracterLectura(texto: caracter, pinyinEnTexto: _pinyin[caracter] ?? ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Buscar dibujando'),
          acciones: [
            IconButton(
              icon: Icon(Icons.undo_rounded, color: c.icono),
              tooltip: tr('Deshacer trazo'),
              onPressed: _deshacer,
            ),
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: c.icono),
              tooltip: tr('Borrar'),
              onPressed: _borrar,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(builder: (context, r) {
            final horizontal = r.maxWidth > r.maxHeight * 1.15;
            final lado = (horizontal ? r.maxHeight : r.maxWidth) - 40;
            final lienzo = Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: lado.clamp(160.0, 520.0),
                height: lado.clamp(160.0, 520.0),
                child: LienzoLibre(trazos: _trazos, alTerminarTrazo: _buscar),
              ),
            );
            final resultados = _Resultados(
              cargando: _modelos == null,
              vacio: _trazos.lista.isEmpty,
              candidatos: _candidatos,
              pinyin: _pinyin,
              onTap: _abrir,
            );
            return horizontal
                ? Row(children: [lienzo, Expanded(child: resultados)])
                : Column(children: [lienzo, Expanded(child: resultados)]);
          }),
        ),
      ),
    );
  }
}

class _Resultados extends StatelessWidget {
  const _Resultados({
    required this.cargando,
    required this.vacio,
    required this.candidatos,
    required this.pinyin,
    required this.onTap,
  });

  final bool cargando;
  final bool vacio;
  final List<String> candidatos;
  final Map<String, String> pinyin;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    if (cargando) {
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.icono)),
            const SizedBox(width: 10),
            Text(tr('Preparando los caracteres…'), style: TextStyle(color: c.suave)),
          ],
        ),
      );
    }
    if (vacio) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Text(
          tr('Dibuja un carácter en el cuadro, de preferencia en su orden de trazos. '
              'Con cada trazo verás aquí los más parecidos.'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: c.suave, height: 1.4),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final (i, car) in candidatos.indexed)
            Material(
              color: i == 0 ? c.boton : c.tarjeta,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: i == 0 ? c.boton : c.bordeTarjeta),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(car),
                child: SizedBox(
                  width: 68,
                  height: 76,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(car, style: TextStyle(fontSize: 32, color: i == 0 ? c.textoBoton : c.tinta)),
                      Text(pinyin[car] ?? '',
                          style: TextStyle(fontSize: 11, color: i == 0 ? c.textoBoton.withValues(alpha: 0.75) : c.tenue)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
