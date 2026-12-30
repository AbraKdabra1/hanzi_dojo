// ─────────────────────────────────────────────────────────────────────────────
// rama_camino.dart — La rama del camino, un tramo por renglón
//
// La rama baja serpenteando por la lista. Cada renglón pinta su tramo (de
// medio paso antes a medio paso después de su flor) con la misma función, así
// que los tramos casan sin saber unos de otros y la lista solo dibuja lo que
// se ve. Se adelgaza hacia la punta; lo que aún no recorres va en tinta clara.
//
// Las flores salen de los mismos dibujos que la rama del fondo
// (SpritesCiruelo, en rama_ciruelo.dart).
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'rama_ciruelo.dart';

/// Cómo está la flor de un renglón.
enum EstadoFlor {
  /// Un botón pequeño y apagado.
  cerrada,

  /// Es la que toca, o la dejaste a medias: el botón entero.
  boton,
  abierta,

  /// Abierta, con un pétalo menos (cayó al lado).
  deshojada,

  /// El renglón no lleva flor (los títulos de cada tramo).
  ninguna,
}

/// Dónde pasa la rama a la altura [t] (la flor del renglón i está en t = i),
/// de 0 a 1 del ancho.
double ramaX(double t) => 0.5 + 0.27 * math.sin(t * 1.12 - 0.9) + 0.012 * math.sin(t * 5.3);

class PintorRamaCamino extends CustomPainter {
  PintorRamaCamino({
    required this.indice,
    required this.total,
    required this.hasta,
    required this.flor,
    required this.nocturno,
    this.anillo,
    this.avance = 0,
    this.fondoAnillo,
  }) : super(repaint: SpritesCiruelo.listos);

  /// Este renglón, cuántos hay y hasta cuál llegaste.
  final int indice, total, hasta;
  final EstadoFlor flor;
  final bool nocturno;

  /// Color del anillo de avance alrededor del botón (null: sin anillo).
  final Color? anillo;
  final Color? fondoAnillo;

  /// Los pasos hechos, de 0 a 1.
  final double avance;

  static const radioFlor = 25.0;
  static const radioAnillo = 33.0;

  static const _tinta = Color(0xFF352B25), _tintaNoche = Color(0xFF7B6D61);

  double _grosor(double t) => 10.5 - 6 * (t / math.max(1, total)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    Offset punto(double t) => Offset(ramaX(t) * size.width, (t - indice + 0.5) * size.height);

    // El tramo recorrido y el que falta (el de la flor actual, mitad y mitad).
    void tramo(double desde, double hasta, double alfa) {
      if (hasta <= desde) return;
      const n = 16;
      final izquierda = <Offset>[], derecha = <Offset>[], centro = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final t = desde + (hasta - desde) * i / n;
        final d = punto(t + 0.01) - punto(t - 0.01);
        final normal = Offset(-d.dy, d.dx) / d.distance;
        // Borde un poco irregular, como de pincel.
        final w = _grosor(t) / 2;
        izquierda.add(punto(t) + normal * (w * (1 + 0.16 * math.sin(t * 17))));
        derecha.add(punto(t) - normal * (w * (1 + 0.16 * math.sin(t * 23 + 1))));
        centro.add(punto(t));
      }
      final contorno = Path()..addPolygon([...izquierda, ...derecha.reversed], true);
      canvas.drawPath(contorno, Paint()..color = (nocturno ? _tintaNoche : _tinta).withValues(alpha: alfa));
      // Pincel seco: una veta por donde se ve el papel.
      if (alfa < 0.5) return;
      final veta = Path()..moveTo(centro.first.dx + 1.2, centro.first.dy);
      for (final (i, p) in centro.indexed) {
        veta.lineTo(p.dx + 1.2 + 0.8 * math.sin((desde + i / n) * 9), p.dy);
      }
      canvas.drawPath(
        veta,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = (nocturno ? const Color(0xFF151311) : const Color(0xFFF8F4EE)).withValues(alpha: 0.28),
      );
    }

    final inicio = indice == 0 ? 0.0 : indice - 0.5;
    final fin = indice == total - 1 ? indice.toDouble() : indice + 0.5;
    const alfaHecho = 0.92, alfaFalta = 0.17;
    if (indice < hasta) {
      tramo(inicio, fin, alfaHecho);
    } else if (indice == hasta) {
      tramo(inicio, indice.toDouble(), alfaHecho);
      tramo(indice.toDouble(), fin, alfaFalta);
    } else {
      tramo(inicio, fin, alfaFalta);
    }

    if (flor == EstadoFlor.ninguna) return;
    final centro = punto(indice.toDouble());
    final sprites = SpritesCiruelo.imagen;
    if (sprites == null) return;

    void sprite(int cual, Offset donde, double radio, {double giro = 0, double alfa = 1}) {
      canvas.save();
      canvas.translate(donde.dx, donde.dy);
      canvas.rotate(giro);
      canvas.drawImageRect(
        sprites,
        SpritesCiruelo.rect(cual),
        Rect.fromCircle(center: Offset.zero, radius: radio),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, alfa),
      );
      canvas.restore();
    }

    final giro = 0.5 * math.sin(indice * 2.4); // ninguna queda igual a otra
    switch (flor) {
      case EstadoFlor.cerrada:
        sprite(SpritesCiruelo.boton, centro, radioFlor * 0.62, giro: giro, alfa: nocturno ? 0.42 : 0.38);
      case EstadoFlor.boton:
        sprite(SpritesCiruelo.boton, centro, radioFlor * 1.02, giro: giro * 0.4);
      case EstadoFlor.abierta:
        sprite(SpritesCiruelo.abierta, centro, radioFlor, giro: giro);
      case EstadoFlor.deshojada:
        sprite(SpritesCiruelo.deshojada, centro, radioFlor, giro: 0);
        // El pétalo, caído del lado donde no está el nombre.
        final lado = ramaX(indice.toDouble()) < 0.5 ? -1 : 1;
        sprite(SpritesCiruelo.petalo, centro + Offset(lado * 25.0, 32), 13, giro: 1.9 * lado);
      case EstadoFlor.ninguna:
    }

    if (anillo case final color?) {
      final rect = Rect.fromCircle(center: centro, radius: radioAnillo);
      final trazo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, 0, math.pi * 2, false, trazo..color = fondoAnillo ?? color.withValues(alpha: 0.2));
      if (avance > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * avance, false, trazo..color = color);
    }
  }

  @override
  bool shouldRepaint(PintorRamaCamino old) =>
      old.indice != indice ||
      old.total != total ||
      old.hasta != hasta ||
      old.flor != flor ||
      old.nocturno != nocturno ||
      old.anillo != anillo ||
      old.avance != avance;
}
