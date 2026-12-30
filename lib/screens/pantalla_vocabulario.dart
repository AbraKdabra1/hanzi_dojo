// ─────────────────────────────────────────────────────────────────────────────
// pantalla_vocabulario.dart — Repaso espaciado de palabras
//
// Como escribir por nivel, pero con las palabras de la lista HSK. La tarjeta es
// widgets/tarjeta_palabra.dart. Primero salen las palabras que tocan hoy (de
// cualquier nivel) y luego nuevas del nivel elegido, empezando por las que usan
// caracteres que ya estudiaste (practica.dart, SesionPalabras).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/modelos.dart' show nombreDeNivel;
import '../datos/practica.dart';
import '../datos/repositorio_practica.dart';
import '../datos/sesion_repaso.dart' show FinSesion;
import '../datos/srs.dart';
import '../widgets/boton_reportar.dart';
import '../widgets/boton_voz.dart';
import '../widgets/comunes.dart';
import '../widgets/fondo_tinta.dart';
import '../widgets/tarjeta_palabra.dart';
import '../widgets/velocidad_voz.dart';
import '../idioma.dart';

class PantallaVocabulario extends StatefulWidget {
  const PantallaVocabulario({super.key, required this.nivel});

  final int nivel;

  @override
  State<PantallaVocabulario> createState() => _PantallaVocabularioState();
}

class _PantallaVocabularioState extends State<PantallaVocabulario> {
  SesionPalabras? _sesion;
  Palabra? _actual;
  bool _cargando = true;
  Key _claveTarjeta = UniqueKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sesion = SesionPalabras(FuentePalabrasRepositorio(DatosApp.de(context)), widget.nivel);
      _siguiente();
    });
  }

  @override
  void dispose() {
    Voz.detener();
    super.dispose();
  }

  Future<void> _siguiente() async {
    setState(() => _cargando = true);
    final p = await _sesion!.siguiente();
    if (!mounted) return;
    setState(() {
      _actual = p;
      _cargando = false;
      _claveTarjeta = UniqueKey();
    });
  }

  Future<void> _calificar(Calificacion calificacion, int duracionMs) async {
    await _sesion!.responder(_actual!, calificacion, duracionMs: duracionMs);
    if (mounted) await _siguiente();
  }

  void _conocido() {
    _sesion!.conocido(_actual!);
    _siguiente();
  }

  @override
  Widget build(BuildContext context) {
    final sesion = _sesion;
    return FondoTintaChina(
      child: Scaffold(
        appBar: BarraSuperior(
          titulo: tr('Vocabulario'),
          subtitulo: sesion == null || (sesion.nuevos + sesion.repasados) == 0
              ? nombreDeNivel(widget.nivel)
              : tr('{0} repasadas · {1} nuevas', [sesion.repasados, sesion.nuevos]),
          acciones: [
            const BotonVelocidad(),
            BotonReportar(donde: () {
              final p = _actual;
              return p == null
                  ? tr('Vocabulario · {0}', [nombreDeNivel(widget.nivel)])
                  : tr('Vocabulario · palabra {0} ({1}) · {2}', [p.palabra, p.pinyin, nombreDeNivel(widget.nivel)]);
            }),
          ],
        ),
        body: SafeArea(top: false, child: _cuerpo(context)),
      ),
    );
  }

  Widget _cuerpo(BuildContext context) {
    final sesion = _sesion;
    if (_cargando || sesion == null) return const Center(child: CircularProgressIndicator());
    final p = _actual;
    if (p == null) {
      if (sesion.fin == FinSesion.limiteDiario) {
        return MensajeCentrado(
          simbolo: '好',
          titulo: tr('Listas las palabras nuevas de hoy'),
          texto: tr('Repasaste {0} y aprendiste {1}. Puedes seguir con más o volver mañana (el límite se cambia en Ajustes).', [sesion.repasados, sesion.nuevos]),
          acciones: [
            FilledButton(
              onPressed: () {
                sesion.estudiarMas();
                _siguiente();
              },
              child: Text(tr('Estudiar más')),
            ),
            OutlinedButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Terminar'))),
          ],
        );
      }
      return MensajeCentrado(
        simbolo: '完',
        titulo: tr('¡Vocabulario al día!'),
        texto: sesion.nuevos + sesion.repasados == 0
            ? tr('No hay palabras por repasar ni nuevas en {0}.', [nombreDeNivel(widget.nivel)])
            : tr('Repasaste {0} y aprendiste {1} palabras.', [sesion.repasados, sesion.nuevos]),
        acciones: [OutlinedButton(onPressed: () => Navigator.maybePop(context), child: Text(tr('Terminar')))],
      );
    }

    return TarjetaPalabra(
      key: _claveTarjeta,
      palabra: p,
      onCalificar: _calificar,
      onConocido: sesion.conocer ? _conocido : null,
    );
  }
}
