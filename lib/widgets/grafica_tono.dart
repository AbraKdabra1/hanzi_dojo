// ─────────────────────────────────────────────────────────────────────────────
// grafica_tono.dart — Tu tono dibujado sobre el de un nativo
//
// La franja ancha es la voz nativa; la línea, la tuya. De izquierda a derecha
// pasa el tiempo; arriba, más agudo. Las dos van centradas y estiradas al mismo
// largo: no importa si tu voz es más grave ni si lo dijiste más despacio, solo
// la forma.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math';

import 'package:flutter/material.dart';

import '../helpers/tono_voz.dart';
import '../idioma.dart';
import '../tema.dart';

class GraficaTono extends StatelessWidget {
  const GraficaTono({super.key, required this.nativa, this.mia, this.alto = 150});

  final CurvaTono nativa;
  final CurvaTono? mia;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Semantics(
      label: mia == null ? tr('Curva del tono nativo') : tr('Tu curva de tono sobre la nativa'),
      child: SizedBox(
        height: alto,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          // Tu línea se dibuja de izquierda a derecha, como la dijiste.
          key: ValueKey(mia),
          tween: Tween(begin: mia == null ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 600),
          builder: (context, avance, _) => CustomPaint(
            painter: _Pintor(
              nativa: nativa.valores,
              mia: mia?.valores,
              avance: avance,
              franja: c.marcado,
              linea: c.tinta,
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón para oír una de las dos voces; el trazo del final dice cuál es en la
/// gráfica (franja ancha, la nativa; línea fina, la tuya).
class BotonOirCurva extends StatelessWidget {
  const BotonOirCurva({super.key, required this.nativa, required this.onTap, this.onLento});

  final bool nativa;
  final VoidCallback onTap;

  /// Al mantener presionado.
  final VoidCallback? onLento;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final grueso = nativa ? 10.0 : 3.0;
    return OutlinedButton.icon(
      onPressed: onTap,
      onLongPress: onLento,
      icon: const Icon(Icons.volume_up_outlined, size: 20),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(nativa ? tr('Nativa') : tr('La tuya')),
          const SizedBox(width: 9),
          Container(
            width: 20,
            height: grueso,
            decoration:
                BoxDecoration(color: nativa ? c.marcado : c.tinta, borderRadius: BorderRadius.circular(grueso / 2)),
          ),
        ],
      ),
    );
  }
}

class _Pintor extends CustomPainter {
  const _Pintor({
    required this.nativa,
    required this.mia,
    required this.avance,
    required this.franja,
    required this.linea,
  });

  final List<double> nativa;
  final List<double>? mia;
  final double avance;
  final Color franja, linea;

  @override
  void paint(Canvas canvas, Size size) {
    // Al menos 8 semitonos de alto: que un tono parejo se vea parejo.
    final todos = [...nativa, ...?mia];
    final techo = max(4.0, todos.reduce(max)), piso = min(-4.0, todos.reduce(min));
    const orilla = 12.0;
    Offset punto(List<double> v, int i) => Offset(
          orilla + (size.width - 2 * orilla) * i / (v.length - 1),
          orilla + (size.height - 2 * orilla) * (techo - v[i]) / (techo - piso),
        );
    Path camino(List<double> v) {
      final ruta = Path()..moveTo(punto(v, 0).dx, punto(v, 0).dy);
      for (var i = 1; i < v.length; i++) {
        final a = punto(v, i - 1), b = punto(v, i), m = (a + b) / 2;
        ruta.quadraticBezierTo(a.dx, a.dy, m.dx, m.dy);
        if (i == v.length - 1) ruta.lineTo(b.dx, b.dy);
      }
      return ruta;
    }

    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(camino(nativa), pincel..color = franja..strokeWidth = 14);
    final v = mia;
    if (v == null) return;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * avance, size.height));
    canvas.drawPath(camino(v), pincel..color = linea..strokeWidth = 3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Pintor o) =>
      o.nativa != nativa || o.mia != mia || o.avance != avance || o.franja != franja || o.linea != linea;
}
