// ─────────────────────────────────────────────────────────────────────────────
// lienzo_libre.dart — Un cuadro para dibujar un carácter sin guía
//
//   LienzoLibre           → el cuadro; los trazos los guarda TrazosLibres.
//   ModelosReconocimiento → los 3,000 caracteres HSK listos para compararlos
//                           con el dibujo (helpers/reconocedor.dart). La primera
//                           vez se preparan en segundo plano (compute; en la
//                           web, en el mismo hilo) y quedan en memoria.
//
// Lo usan «Buscar dibujando» y la parte escrita del simulacro. Para practicar
// un carácter trazo por trazo está lienzo_escritura.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../datos/repositorio.dart';
import '../helpers/reconocedor.dart';
import '../painters/grid_painter.dart';
import '../tema.dart';

class ModelosReconocimiento {
  ModelosReconocimiento._();

  static Future<List<ModeloTrazos>>? _modelos;

  static Future<List<ModeloTrazos>> de(Repositorio repo) => _modelos ??= () async {
        final filas = await repo.medianasHsk();
        return compute(_armarModelos, filas);
      }();
}

/// En otro isolate (compute necesita una función de primer nivel).
List<ModeloTrazos> _armarModelos(List<(String, String)> filas) =>
    [for (final (c, json) in filas) Reconocedor.modeloDeJson(c, json)];

/// Los trazos dibujados (el lienzo se repinta solo cuando cambian).
class TrazosLibres extends ChangeNotifier {
  final List<List<Offset>> lista = [];

  void empezar(Offset p) {
    lista.add([p]);
    notifyListeners();
  }

  void agregar(Offset p) {
    if (lista.isEmpty) return;
    lista.last.add(p);
    notifyListeners();
  }

  void deshacer() {
    if (lista.isEmpty) return;
    lista.removeLast();
    notifyListeners();
  }

  void borrar() {
    lista.clear();
    notifyListeners();
  }
}

class LienzoLibre extends StatelessWidget {
  const LienzoLibre({super.key, required this.trazos, this.alTerminarTrazo});

  final TrazosLibres trazos;
  final VoidCallback? alTerminarTrazo;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Container(
      decoration: BoxDecoration(
        color: c.lienzo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.bordeLienzo, width: 1.5),
        boxShadow: [BoxShadow(color: c.sombra, blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Listener(
        onPointerDown: (e) => trazos.empezar(e.localPosition),
        onPointerMove: (e) => trazos.agregar(e.localPosition),
        onPointerUp: (_) => alTerminarTrazo?.call(),
        // Recortado a las esquinas redondeadas: que las diagonales de la
        // cuadrícula (y los trazos) no se salgan del cuadro.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14.5),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: GridPainter(color: c.cuadricula),
              foregroundPainter: _PintorTrazos(trazos, c.trazo),
              size: Size.infinite,
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorTrazos extends CustomPainter {
  _PintorTrazos(this.trazos, this.color) : super(repaint: trazos);

  final TrazosLibres trazos;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.035
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final t in trazos.lista) {
      if (t.length == 1) {
        canvas.drawCircle(t.first, pincel.strokeWidth / 2, Paint()..color = color);
        continue;
      }
      final ruta = Path()..moveTo(t.first.dx, t.first.dy);
      for (final p in t.skip(1)) {
        ruta.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(ruta, pincel);
    }
  }

  @override
  bool shouldRepaint(_PintorTrazos old) => old.color != color || old.trazos != trazos;
}
