// ─────────────────────────────────────────────────────────────────────────────
// pista_roja_painter.dart — Muestra en rojo el trazo que tocaba
//
// Aparece un instante cuando el trazo que dibujaste no coincide con el que
// sigue, para que veas dónde y cómo iba.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import 'geometria.dart';

class PistaRojaPainter extends CustomPainter {
  const PistaRojaPainter(this.contorno, {required this.color});

  /// Contorno del trazo esperado (coordenadas de 1024×1024).
  final Path contorno;

  /// El rojo de error del tema (aquí va translúcido).
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pintura = Paint()
      ..color = color.withValues(alpha: 0.38)
      ..style = PaintingStyle.fill;
    canvas.save();
    GeometriaLienzo.aplicar(canvas, size);
    canvas.drawPath(contorno, pintura);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PistaRojaPainter old) => !identical(old.contorno, contorno) || old.color != color;
}
