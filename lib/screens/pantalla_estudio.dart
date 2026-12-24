// ─────────────────────────────────────────────────────────────────────────────
// pantalla_estudio.dart — Escribir por nivel, por radical o un solo carácter
//
// La tarjeta (qué escribir, el lienzo y la calificación) es
// widgets/tarjeta_escribir.dart. Qué carácter sigue lo decide SesionEstudio:
// repasos vencidos, "Difícil" que vuelven en la misma sesión y nuevos hasta tu
// límite diario. Los nuevos primero se copian y unas tarjetas después se
// escriben de memoria.
//
// Al calificar se guarda también en el historial cuánto tardaste, qué trazos
// fallaste (y si fue al revés) y si tenías la silueta a la vista.
//
// La sesión de todos los días, mezclada con palabras y frases, es
// pantalla_sesion.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart';
import '../datos/reporte.dart' show TipoReporte;
import '../datos/repositorio.dart';
import '../datos/sesion_estudio.dart';
import '../datos/srs.dart';
import '../idioma.dart';
import '../tema.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_escribir.dart';
import 'pantalla_reporte.dart';

class PantallaEstudio extends StatefulWidget {
  const PantallaEstudio({super.key, required this.filtro});

  final FiltroEstudio filtro;

  @override
  State<PantallaEstudio> createState() => _PantallaEstudioState();
}

class _PantallaEstudioState extends State<PantallaEstudio> {
  late final Repositorio _repo = DatosApp.de(context);
  late final SesionEstudio _sesion = SesionEstudio(FuenteRepositorio(_repo), widget.filtro);

  /// Una clave nueva por tarjeta, para que cada una empiece limpia (aunque se
  /// repita el mismo carácter).
  GlobalKey<TarjetaEscribirState> _claveTarjeta = GlobalKey();

  Caracter? _actual;
  Radical? _radical;
  bool _cargando = true;

  /// Ajuste caligráfico (de Ajustes); se lee una vez al abrir la sesión.
  bool _ajusteCaligrafico = true;

  /// Los que se enseñaron en esta sesión: se preguntan sin silueta.
  final Set<int> _vistos = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ajuste = await _repo.ajusteCaligrafico();
      if (!mounted) return;
      _ajusteCaligrafico = ajuste;
      await _cargarSiguiente();
    });
  }

  /// true mientras se pide la siguiente tarjeta (evita pedir dos a la vez si
  /// se toca "Estudiar más" dos veces seguidas).
  bool _pidiendo = false;

  Future<void> _cargarSiguiente() async {
    if (_pidiendo) return;
    _pidiendo = true;
    try {
      setState(() => _cargando = true);
      final c = await _sesion.siguiente();
      final r = c == null ? null : await _repo.radical(c.radical);
      if (!mounted) return;
      setState(() {
        _actual = c;
        _radical = r;
        _cargando = false;
        _claveTarjeta = GlobalKey();
      });
    } finally {
      _pidiendo = false;
    }
  }

  Future<void> _calificar(Calificacion c, DetallePractica detalle) async {
    await _sesion.responder(_actual!, c, detalle: detalle);
    if (!mounted) return;
    _vistos.remove(_actual!.id);
    if (widget.filtro.esUnico) {
      Navigator.pop(context);
      return;
    }
    await _cargarSiguiente();
  }

  void _conocido() {
    _sesion.conocido(_actual!);
    _vistos.add(_actual!.id);
    _cargarSiguiente();
  }

  @override
  Widget build(BuildContext context) {
    final c = _actual;
    final colores = context.colores;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: widget.filtro.titulo,
          acciones: [
            if (c != null)
              IconButton(
                icon: Icon(Icons.flag_outlined, color: colores.icono),
                tooltip: tr('Reportar un error en este carácter'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaReporte(
                      tipo: TipoReporte.contenido,
                      donde: tr('Carácter {0} ({1}) · {2}', [c.caracter, c.pinyin, nombreDeNivel(c.nivelHsk)]),
                    ),
                  ),
                ),
              ),
            if (c != null)
              IconButton(
                icon: Icon(Icons.refresh, color: colores.icono),
                tooltip: tr('Reiniciar trazos'),
                onPressed: () => _claveTarjeta.currentState?.reiniciar(),
              ),
          ],
        ),
        body: SafeArea(
          child: c == null
              ? (_cargando ? Center(child: CircularProgressIndicator(color: colores.icono)) : _vistaFin())
              : TarjetaEscribir(
                  key: _claveTarjeta,
                  caracter: c,
                  radical: _radical,
                  ajusteCaligrafico: _ajusteCaligrafico,
                  conSilueta: conSiluetaPara(c.progreso, recienVisto: _vistos.contains(c.id)),
                  onCalificar: _calificar,
                  onConocido: _sesion.conocer ? _conocido : null,
                ),
        ),
      ),
    );
  }

  // ── Fin de la sesión ─────────────────────────────────────────────────────

  Widget _vistaFin() {
    final resumen = tr('Nuevos: {0} · Repasados: {1}', [_sesion.nuevos, _sesion.repasados]);
    final volver = OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Volver')));
    return switch (_sesion.fin) {
      FinSesion.limiteDiario => MensajeCentrado(
          simbolo: '好',
          titulo: tr('Cumpliste tu meta de caracteres nuevos por hoy'),
          texto: tr('{0}\n\nPuedes seguir con más nuevos o volver mañana para tus repasos.', [resumen]),
          acciones: [
            volver,
            FilledButton(
              onPressed: () {
                _sesion.estudiarMas();
                _cargarSiguiente();
              },
              child: Text(tr('Estudiar más')),
            ),
          ],
        ),
      FinSesion.unicoTerminado => MensajeCentrado(simbolo: '完', titulo: tr('Práctica terminada'), acciones: [volver]),
      _ => MensajeCentrado(
          simbolo: '完',
          titulo: tr('No hay nada pendiente aquí'),
          texto: tr('{0}\n\nTerminaste los nuevos y los repasos de este grupo por ahora.', [resumen]),
          acciones: [volver],
        ),
    };
  }
}
