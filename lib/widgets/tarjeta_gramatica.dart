// ─────────────────────────────────────────────────────────────────────────────
// tarjeta_gramatica.dart — Un punto de gramática: la estructura, una
// explicación breve y tres ejemplos que se pueden oír
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../datos/camino.dart';
import '../datos/frases.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'tarjeta_vidrio.dart';

/// Ocupando la pantalla, con su botón para seguir (en los pasos).
class TarjetaGramatica extends StatelessWidget {
  const TarjetaGramatica({super.key, required this.punto, required this.onSiguiente});

  final PuntoGramatica punto;
  final VoidCallback onSiguiente;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: VistaGramatica(punto: punto),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: onSiguiente,
                child: Text(tr('Siguiente'), style: const TextStyle(fontSize: 16)),
              ),
            ),
          ),
        ],
      );
}

class VistaGramatica extends StatelessWidget {
  const VistaGramatica({super.key, required this.punto});

  final PuntoGramatica punto;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return TarjetaVidrio(
      relleno: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(punto.titulo, style: TextStyle(fontSize: 14, color: c.suave)),
          const SizedBox(height: 6),
          Text(punto.estructura, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.35)),
          const SizedBox(height: 10),
          Text(punto.explicacion, style: const TextStyle(fontSize: 15.5, height: 1.45)),
          const SizedBox(height: 12),
          for (final o in punto.ejemplos) ...[
            Divider(height: 1, color: c.separador),
            RenglonOracion(oracion: o),
          ],
        ],
      ),
    );
  }
}

/// Una oración con su pinyin y su traducción; al tocarla, suena.
class RenglonOracion extends StatelessWidget {
  const RenglonOracion({super.key, required this.oracion});

  final Oracion oracion;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(oracion.chino, style: const TextStyle(fontSize: 20, height: 1.3)),
                Text(oracion.pinyin, style: TextStyle(fontSize: 13.5, color: c.suave)),
                Text(oracion.traduccion, style: TextStyle(fontSize: 13.5, color: c.suave)),
              ],
            ),
          ),
          BotonVoz(texto: oracion.chino, pinyin: oracion.silabas),
        ],
      ),
    );
  }
}
