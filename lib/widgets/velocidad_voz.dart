// ─────────────────────────────────────────────────────────────────────────────
// velocidad_voz.dart — Qué tan rápido hablan las voces
//
//   BotonVelocidad    → «1×», arriba en las pantallas donde algo suena. Abre una
//                       hoja para elegirla; vale para toda la app, también para
//                       lo que esté sonando, y se recuerda.
//   SelectorVelocidad → las cinco velocidades en un renglón (la hoja,
//                       Ajustes › Voz y la barra de Leer).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/repositorio.dart';
import '../datos/repositorio_practica.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';

/// 1.25 → '1.25×', 1.0 → '1×'.
String etiquetaVelocidad(double v) => '${v.toString().replaceFirst(RegExp(r'\.0$'), '')}×';

class SelectorVelocidad extends StatelessWidget {
  const SelectorVelocidad({super.key, required this.velocidad, required this.onCambiar, this.alto = 44});

  final double velocidad;
  final ValueChanged<double> onCambiar;
  final double alto;

  /// La de toda la app: la cambia y la guarda.
  static Widget deLaVoz({VoidCallback? alCambiar}) => ValueListenableBuilder<double>(
        valueListenable: Voz.ritmo,
        builder: (context, v, _) => SelectorVelocidad(
          velocidad: v,
          onCambiar: (nueva) async {
            final repo = DatosApp.de(context);
            await Voz.elegirVelocidad(nueva);
            await repo.guardarVelocidadVoz(nueva);
            alCambiar?.call();
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Row(
      children: [
        for (final v in AjustesLectura.velocidades)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                button: true,
                selected: v == velocidad,
                label: tr('Velocidad {0}', [etiquetaVelocidad(v)]),
                excludeSemantics: true,
                onTap: () => onCambiar(v),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onCambiar(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: alto,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == velocidad ? c.boton : c.separador,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      etiquetaVelocidad(v),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: v == velocidad ? FontWeight.w700 : FontWeight.w500,
                        color: v == velocidad ? c.textoBoton : c.suave,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class BotonVelocidad extends StatelessWidget {
  const BotonVelocidad({super.key});

  void _abrir(BuildContext context) {
    final c = context.colores;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => Container(
        decoration: BoxDecoration(
          color: c.hoja.withValues(alpha: 1),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.fromLTRB(17, 18, 17, MediaQuery.paddingOf(contexto).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Velocidad de la voz'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            SelectorVelocidad.deLaVoz(),
            const SizedBox(height: 12),
            Text(tr('Se queda así en toda la app.'), style: TextStyle(fontSize: 13, color: c.suave)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ValueListenableBuilder<double>(
      valueListenable: Voz.ritmo,
      builder: (context, v, _) => Center(
        child: Tooltip(
          message: tr('Velocidad de la voz'),
          child: Semantics(
            button: true,
            label: tr('Velocidad {0}', [etiquetaVelocidad(v)]),
            excludeSemantics: true,
            onTap: () => _abrir(context),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => _abrir(context),
              // Se ve chico, pero se toca en 48 × 48.
              child: SizedBox(
                height: 48,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48),
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: v == 1 ? null : c.separador,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.bordeTarjeta, width: 1.2),
                      ),
                      child: Text(
                        etiquetaVelocidad(v),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.icono),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
