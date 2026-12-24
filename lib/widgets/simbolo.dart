// ─────────────────────────────────────────────────────────────────────────────
// simbolo.dart — Un carácter chino en lugar de un emoji
//
// La app enseña caracteres, así que sus símbolos también lo son: 写 escribir,
// 听 escuchar, 读 leer, 说 hablar. Van en tinta, siempre junto a su nombre en
// el idioma de la app (el carácter solo acompaña; el lector de pantalla no lo
// dice, porque ya lee el nombre).
//
//   Simbolo   el carácter dentro de un círculo. Con [sigue] se llena del
//             acento: es lo que toca ahora. Uno por pantalla, como mucho.
//   Sello     el carácter en un cuadro rojo, como el sello de un calígrafo:
//             solo para los logros. Sin ganar, queda en contorno.
//   FilaLista un renglón tocable: símbolo, nombre, una línea que dice lo que
//             toca y, a la derecha, un número, un candado o ›. Lo usan el
//             inicio, Practicar y Estudiar (dentro de TarjetaFilas).
//
// Cada carácter usado aquí debe existir en la fuente recortada de la app
// (NotoSansSC): lo revisa test/calma_test.dart.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

import '../tema.dart';
import 'tarjeta_vidrio.dart';

class Simbolo extends StatelessWidget {
  const Simbolo(this.hanzi, {super.key, this.tamano = 44, this.sigue = false});

  final String hanzi;

  /// Diámetro del círculo.
  final double tamano;

  /// Es lo que toca ahora: se llena del acento.
  final bool sigue;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ExcludeSemantics(
      child: Container(
        width: tamano,
        height: tamano,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: sigue ? c.acento : c.burbuja,
          border: Border.all(color: sigue ? c.acento : c.bordeBurbuja),
        ),
        child: _Caracter(hanzi, tamano: tamano * 0.48, color: sigue ? c.textoAcento : c.tinta),
      ),
    );
  }
}

class Sello extends StatelessWidget {
  const Sello(this.hanzi, {super.key, this.tamano = 48, this.ganado = true});

  final String hanzi;
  final double tamano;
  final bool ganado;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return ExcludeSemantics(
      child: Container(
        width: tamano,
        height: tamano,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ganado ? c.acento : null,
          borderRadius: BorderRadius.circular(tamano * 0.18),
          border: Border.all(color: ganado ? c.acento : c.tenue.withValues(alpha: 0.5), width: 1.4),
        ),
        child: _Caracter(hanzi, tamano: tamano * 0.56, color: ganado ? c.textoAcento : c.tenue),
      ),
    );
  }
}

/// El carácter centrado de verdad: sin el aire que la fuente deja arriba y
/// abajo, y sin crecer con la letra grande del teléfono (se saldría del
/// círculo; el nombre, al lado, sí crece).
class _Caracter extends StatelessWidget {
  const _Caracter(this.hanzi, {required this.tamano, required this.color});

  final String hanzi;
  final double tamano;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        hanzi,
        textScaler: TextScaler.noScaling,
        textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false),
        style: TextStyle(fontSize: tamano, height: 1, color: color, fontWeight: FontWeight.w500),
      );
}

/// Un renglón de lista. Con [bloqueado] se ve apagado; [avance] dibuja una
/// barrita bajo el texto.
class FilaLista extends StatelessWidget {
  const FilaLista({
    super.key,
    required this.hanzi,
    required this.titulo,
    required this.detalle,
    required this.onTap,
    this.sigue = false,
    this.dato,
    this.bloqueado = false,
    this.pista,
    this.avance,
  });

  final String hanzi;
  final String titulo;

  /// Lo que toca, en una línea.
  final String detalle;
  final VoidCallback onTap;

  /// Es lo que toca ahora (ver Simbolo).
  final bool sigue;

  /// Algo corto a la derecha («12 / 88»).
  final String? dato;
  final bool bloqueado;

  /// Lo que dice además el lector de pantalla (por qué tiene candado).
  final String? pista;
  final double? avance;

  /// Dónde empieza el texto (para alinear los divisores de la lista).
  static const sangria = 74.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Semantics(
      button: true,
      hint: pista,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
          child: Row(
            children: [
              Opacity(opacity: bloqueado ? 0.55 : 1, child: Simbolo(hanzi, sigue: sigue)),
              const SizedBox(width: 14),
              Expanded(
                child: Opacity(
                  opacity: bloqueado ? 0.7 : 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.tinta)),
                      const SizedBox(height: 2),
                      Text(
                        detalle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: c.suave, height: 1.3),
                      ),
                      if (avance case final a?) ...[
                        const SizedBox(height: 7),
                        LinearProgressIndicator(
                          value: a,
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(3),
                          backgroundColor: c.separador,
                          color: c.tinta,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (dato case final d?) ...[
                const SizedBox(width: 10),
                Text(d, style: TextStyle(fontSize: 12, color: c.tenue)),
              ],
              const SizedBox(width: 8),
              Icon(
                bloqueado ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
                size: bloqueado ? 20 : 24,
                color: c.tenue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [ListaFilas] dentro de una tarjeta.
class TarjetaFilas extends StatelessWidget {
  const TarjetaFilas({super.key, required this.filas});

  final List<Widget> filas;

  static const _radio = 18.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TarjetaVidrio(
          radio: _radio,
          relleno: EdgeInsets.zero,
          // El brillo al tocar un renglón no se sale de las esquinas.
          child: ClipRRect(borderRadius: BorderRadius.circular(_radio), child: ListaFilas(filas: filas)),
        ),
      );
}

/// Varias [FilaLista] juntas, con una línea fina entre una y otra.
class ListaFilas extends StatelessWidget {
  const ListaFilas({super.key, required this.filas});

  final List<Widget> filas;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < filas.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: FilaLista.sangria, color: context.colores.separador),
            filas[i],
          ],
        ],
      );
}
