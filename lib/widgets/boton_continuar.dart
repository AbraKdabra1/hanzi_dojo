// ─────────────────────────────────────────────────────────────────────────────
// boton_continuar.dart — El botón grande de lo que toca (Camino y Repasar)
//
// En el acento si hay algo pendiente; si no, en papel y sin insistir.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../tema.dart';

class BotonContinuar extends StatelessWidget {
  const BotonContinuar({
    super.key,
    required this.titulo,
    required this.detalle,
    required this.pendiente,
    required this.onTap,
  });

  final String titulo;

  /// Cuánto es, en una línea.
  final String detalle;
  final bool pendiente;

  /// null: mientras carga, o si no hay nada que hacer.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final texto = pendiente ? c.textoAcento : c.tinta;
    return Material(
      color: pendiente ? c.acento : c.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: pendiente ? BorderSide.none : BorderSide(color: c.bordeLienzo, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(titulo, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: texto)),
                      if (detalle.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(detalle, style: TextStyle(fontSize: 13.5, height: 1.3, color: texto)),
                      ],
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 10),
                  Icon(Icons.arrow_forward_rounded, color: texto),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
