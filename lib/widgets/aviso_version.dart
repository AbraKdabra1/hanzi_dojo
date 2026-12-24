// ─────────────────────────────────────────────────────────────────────────────
// aviso_version.dart — La pregunta y el aviso de versión nueva
//
//   preguntarAvisoVersiones  la única vez que se pregunta si quieres el aviso
//                            (después se cambia en Ajustes).
//   TarjetaVersionNueva      el aviso, arriba en Ajustes: «Actualizar» (baja la
//                            versión ahí mismo y abre el instalador) o «Ahora
//                            no». En el inicio solo hay un punto sobre «Yo».
//
// La consulta y sus reglas están en helpers/actualizaciones.dart; la descarga
// y la instalación, en helpers/instalador.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../helpers/actualizaciones.dart';
import '../helpers/archivos.dart';
import '../helpers/instalador.dart';
import '../idioma.dart';
import '../tema.dart';
import 'simbolo.dart';
import 'tarjeta_vidrio.dart';

/// true = sí, false = no; null si se cerró sin elegir (se vuelve a preguntar
/// otro día).
Future<bool?> preguntarAvisoVersiones(BuildContext context) => showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(tr('¿Te aviso cuando haya una versión nueva?')),
        content: Text(tr(
            'Una vez al día, la app puede revisar en GitHub si salió una versión nueva y avisarte aquí. Solo consulta el número de versión: no envía nada sobre ti ni sobre tu progreso. Puedes cambiarlo en Ajustes.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(contexto, false), child: Text(tr('No, gracias'))),
          FilledButton(onPressed: () => Navigator.pop(contexto, true), child: Text(tr('Sí, avísame'))),
        ],
      ),
    );

/// Abre la descarga de [nueva] en el navegador (el APK de este teléfono o la
/// página): en iPhone, y si la app no pudo instalarla.
Future<void> descargarVersion(BuildContext context, VersionNueva nueva) async {
  final aviso = ScaffoldMessenger.of(context);
  final ok = await Archivos.abrirEnlace(nueva.descarga).catchError((Object _) => false);
  aviso.showSnackBar(SnackBar(
    duration: const Duration(seconds: 8),
    content: Text(ok
        ? tr('Cuando termine de bajar, ábrelo e instálalo: se instala encima, sin perder tu progreso.')
        : tr('No encontré un navegador para descargarla.')),
  ));
}

class TarjetaVersionNueva extends StatefulWidget {
  const TarjetaVersionNueva({super.key, required this.nueva, required this.onDescartar});

  final VersionNueva nueva;
  final VoidCallback onDescartar;

  @override
  State<TarjetaVersionNueva> createState() => _TarjetaVersionNuevaState();
}

class _TarjetaVersionNuevaState extends State<TarjetaVersionNueva> {
  final _instalador = Instalador.unico;

  VersionNueva get _nueva => widget.nueva;

  @override
  void initState() {
    super.initState();
    if (_nueva.instalable) _instalador.revisar(_nueva);
  }

  @override
  void didUpdateWidget(TarjetaVersionNueva anterior) {
    super.didUpdateWidget(anterior);
    if (_nueva.instalable && _nueva.version != anterior.nueva.version) _instalador.revisar(_nueva);
  }

  /// Baja la versión y, si sigues aquí, abre el instalador.
  Future<void> _actualizar() async {
    await _instalador.bajar(_nueva);
    final viendo = WidgetsBinding.instance.lifecycleState;
    if (!mounted || _instalador.fase != FaseInstalador.lista) return;
    if (viendo == null || viendo == AppLifecycleState.resumed) await _instalar();
  }

  Future<void> _instalar() async {
    if (await _instalador.instalar(_nueva) != ResultadoInstalar.sinPermiso || !mounted) return;
    final abrir = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text(tr('Falta un permiso')),
        content: Text(tr(
            'Android necesita tu permiso para que Meizi Hanzi instale sus versiones nuevas. En la pantalla que sigue, actívalo y regresa. Solo se hace una vez.\n\nSi la app se cierra, ábrela y vuelve a Ajustes: lo que ya bajó sigue aquí.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(contexto, false), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(contexto, true), child: Text(tr('Continuar'))),
        ],
      ),
    );
    if (abrir == true && await _instalador.pedirPermiso()) await _instalador.instalar(_nueva);
  }

  void _descartar() {
    _instalador.olvidar();
    widget.onDescartar();
  }

  static int _mb(int bytes) => (bytes / (1024 * 1024)).round();

  /// Qué pasa ahora, debajo de la versión.
  String? get _detalle {
    if (!_nueva.instalable) return null;
    final total = _mb(_nueva.tamano!);
    return switch (_instalador.fase) {
      FaseInstalador.espera => tr('Son {0} MB. Se instala encima, sin perder tu progreso.', [total]),
      FaseInstalador.bajando => tr('Bajando: {0} de {1} MB', [_mb(_instalador.bajados), total]),
      FaseInstalador.comprobando => tr('Comprobando que sea el archivo oficial…'),
      FaseInstalador.lista => tr('Ya bajó. Android te pedirá confirmar la instalación.'),
      FaseInstalador.falla => switch (_instalador.falla) {
          FallaInstalador.conexion => tr('Se cortó la conexión. Si lo intentas otra vez, sigue desde donde se quedó.'),
          FallaInstalador.espacio => tr('No hay espacio en el teléfono. Libera unos {0} MB e inténtalo otra vez.', [total * 3]),
          FallaInstalador.archivo => tr('El archivo llegó dañado o no era el oficial, así que lo borré.'),
          _ => tr('Android no dejó instalarla desde aquí. Puedes bajarla con el navegador.'),
        },
    };
  }

  List<Widget> _botones(BuildContext context) {
    final suave = TextStyle(color: context.colores.suave);
    Widget boton(String texto, VoidCallback accion, {bool principal = false}) => principal
        ? FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18)),
            onPressed: accion,
            child: Text(texto),
          )
        : TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
            onPressed: accion,
            child: Text(texto, style: suave),
          );

    final novedades = boton(tr('Novedades'), () => Archivos.abrirEnlace(_nueva.pagina));
    final ahoraNo = boton(tr('Ahora no'), _descartar);
    final navegador = boton(tr('Con el navegador'), () => descargarVersion(context, _nueva));
    if (!_nueva.instalable) {
      return [
        novedades,
        ahoraNo,
        boton(tr('Descargar'), () => descargarVersion(context, _nueva), principal: true),
      ];
    }
    return switch (_instalador.fase) {
      FaseInstalador.espera => [novedades, ahoraNo, boton(tr('Actualizar'), _actualizar, principal: true)],
      FaseInstalador.bajando => [boton(tr('Cancelar'), _instalador.cancelar)],
      FaseInstalador.comprobando => const [],
      FaseInstalador.lista => [novedades, ahoraNo, boton(tr('Instalar'), _instalar, principal: true)],
      FaseInstalador.falla => [ahoraNo, navegador, boton(tr('Reintentar'), _actualizar, principal: true)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ListenableBuilder(
      listenable: _instalador,
      builder: (context, _) {
        final fase = _nueva.instalable ? _instalador.fase : FaseInstalador.espera;
        final detalle = _detalle;
        final botones = _botones(context);
        return TarjetaVidrio(
          relleno: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Simbolo('新', tamano: 34), // nuevo
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Versión nueva: {0}', [_nueva.version]),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        if (detalle != null)
                          Semantics(
                            liveRegion: fase != FaseInstalador.bajando,
                            child: Text(detalle, style: TextStyle(fontSize: 13, color: c.suave, height: 1.3)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (fase == FaseInstalador.bajando || fase == FaseInstalador.comprobando)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(
                    value: fase == FaseInstalador.bajando
                        ? (_instalador.bajados / _nueva.tamano!).clamp(0.0, 1.0).toDouble()
                        : null,
                  ),
                ),
              if (botones.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: botones,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
