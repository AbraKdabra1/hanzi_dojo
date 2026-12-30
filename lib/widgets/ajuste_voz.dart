// ─────────────────────────────────────────────────────────────────────────────
// ajuste_voz.dart — Ajustes › Voz: quién lee las oraciones y qué tan rápido
//
// Las opciones de FuenteVoz (helpers/motor_voz.dart). Al elegir una se oye una
// frase con ella, y abajo dice si sonó; si no, por qué y qué se puede hacer.
// «Probar» la repite, y además vuelve a intentar con las voces que no sonaron
// antes y busca las que se acaben de instalar.
//
// La voz de Google solo se ofrece en Android. No viene con la app: es de
// Google y se instala aparte.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../datos/datos_app.dart';
import '../datos/repositorio_practica.dart';
import '../helpers/archivos.dart';
import '../helpers/motor_voz.dart';
import '../idioma.dart';
import '../tema.dart';
import 'boton_voz.dart';
import 'tarjeta_vidrio.dart';
import 'velocidad_voz.dart';

class AjusteVoz extends StatefulWidget {
  const AjusteVoz({super.key});

  /// La frase de prueba: son más de dos grabaciones y trae 哪儿, que solo se oye
  /// completa con la voz del teléfono.
  static const frase = '你好！你在哪儿？';
  static const pinyin = ['nǐ', 'hǎo', '', 'nǐ', 'zài', 'nǎr', '', ''];

  static final paginaGoogle = Uri.parse('https://play.google.com/store/apps/details?id=${MotorVoz.google}');

  @override
  State<AjusteVoz> createState() => _AjusteVozState();
}

class _AjusteVozState extends State<AjusteVoz> {
  FuenteVoz _fuente = MotorVoz.fuente;

  /// null mientras se revisa.
  EstadoVoz? _estado;

  /// Lo que se oyó en la última prueba (null = todavía no se prueba).
  ResultadoVoz? _sono;
  bool _probando = false;

  @override
  void initState() {
    super.initState();
    Voz.estado().then((estado) {
      if (mounted && !_probando) setState(() => _estado = estado);
    });
  }

  Future<void> _elegir(FuenteVoz? fuente) async {
    if (fuente == null || fuente == _fuente) return;
    setState(() => _fuente = fuente);
    Voz.elegir(fuente);
    await DatosApp.de(context).guardarFuenteVoz(fuente);
    await _probar();
  }

  Future<void> _probar() async {
    final fuente = _fuente;
    setState(() {
      _probando = true;
      _sono = null;
    });
    final sono = await Voz.decir(AjusteVoz.frase, pinyin: AjusteVoz.pinyin, probando: true);
    final estado = await Voz.estado();
    // Si mientras tanto se eligió otra, lo que cuenta es la prueba de esa.
    if (!mounted || fuente != _fuente) return;
    setState(() {
      _probando = false;
      _sono = sono;
      _estado = estado;
    });
  }

  /// Con otra velocidad, la frase se vuelve a oír.
  void _oirVelocidad() => Voz.decir(AjusteVoz.frase, pinyin: AjusteVoz.pinyin);

  Future<void> _abrir(Future<bool> Function() que) async {
    final ok = await que().catchError((Object _) => false);
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Tu teléfono no dejó abrir esa pantalla.'))));
  }

  String _detalle(FuenteVoz fuente) => switch (fuente) {
        FuenteVoz.automatica => tr('Las oraciones y los textos de la app ya vienen grabados. Los libros que tú agregues, con la voz de tu teléfono y, si no suena, palabra por palabra.'),
        FuenteVoz.telefono => MotorVoz.porDefecto.isEmpty
            ? tr('La que esté elegida en los ajustes del teléfono.')
            : tr('La que está elegida en los ajustes del teléfono: {0}.', [MotorVoz.nombre(MotorVoz.porDefecto)]),
        FuenteVoz.google => MotorVoz.hayGoogle ? tr('Está instalada.') : tr('No está instalada.'),
        FuenteVoz.grabaciones => tr('Las oraciones y los textos de la app, completos. Los libros que tú agregues, palabra por palabra.'),
      };

  /// Cómo quedó la voz elegida.
  String? get _mensaje {
    if (_probando) return tr('Probando…');
    if (_sono == ResultadoVoz.vozDelTelefono) {
      final nombre = MotorVoz.nombre(MotorVoz.activo);
      return nombre.isEmpty
          ? tr('Sonó la voz del teléfono. Si no la oíste, sube el volumen o elige otra.')
          : tr('Sonó la voz de {0}. Si no la oíste, sube el volumen o elige otra.', [nombre]);
    }
    return switch (_estado) {
      null || EstadoVoz.lista || EstadoVoz.apagada => null,
      EstadoVoz.noInstalada when _fuente == FuenteVoz.google => tr(
          'Es una app aparte: «Speech Recognition & Synthesis», de Google. Instálala, baja la voz en chino en los ajustes de voz y toca Probar. En algunos teléfonos Huawei puede no funcionar. Mientras tanto suenan las grabaciones.'),
      EstadoVoz.noInstalada => tr('Tu teléfono no tiene ninguna voz instalada. Suenan las grabaciones.'),
      EstadoVoz.sinChino => tr(
          'Esa voz no habla chino. Quizá puedas bajar el chino en los ajustes de voz. Mientras tanto suenan las grabaciones.'),
      EstadoVoz.muda => tr('Esa voz no sonó, así que suenan las grabaciones. Toca Probar para intentarlo otra vez.'),
      EstadoVoz.sinRespuesta =>
        tr('La voz del teléfono no contesta, así que suenan las grabaciones. Cierra la app y ábrela para intentarlo otra vez.'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final suave = TextStyle(fontSize: 13, color: c.suave, height: 1.3);
    final mensaje = _mensaje;
    final conProblema = !_probando &&
        _sono != ResultadoVoz.vozDelTelefono &&
        !{null, EstadoVoz.lista, EstadoVoz.apagada}.contains(_estado);

    Widget opcion(FuenteVoz fuente, String titulo) => RadioListTile<FuenteVoz>(
          contentPadding: EdgeInsets.zero,
          value: fuente,
          title: Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          subtitle: Text(_detalle(fuente), style: suave),
        );

    return TarjetaVidrio(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Voz'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr('Quién lee las oraciones. Casi todas las palabras sueltas suenan con hablantes nativos.'), style: suave),
          RadioGroup<FuenteVoz>(
            groupValue: _fuente,
            onChanged: _elegir,
            child: Column(
              children: [
                opcion(FuenteVoz.automatica, tr('Automática (recomendada)')),
                opcion(FuenteVoz.telefono, kIsWeb ? tr('Voz del navegador') : tr('Voz del teléfono')),
                if (MotorVoz.conMotores) opcion(FuenteVoz.google, tr('Voz de Google')),
                opcion(FuenteVoz.grabaciones, tr('Solo las grabaciones')),
              ],
            ),
          ),
          if (mensaje != null) ...[
            const SizedBox(height: 4),
            Semantics(liveRegion: true, child: Text(mensaje, style: suave)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(onPressed: _probando ? null : _probar, child: Text(tr('Probar'))),
              if (conProblema && MotorVoz.conMotores) ...[
                if (_fuente == FuenteVoz.google && !MotorVoz.hayGoogle)
                  TextButton(
                    onPressed: () => _abrir(() => Archivos.abrirEnlace(AjusteVoz.paginaGoogle)),
                    child: Text(tr('Ver en Google Play')),
                  ),
                TextButton(onPressed: () => _abrir(Archivos.abrirAjustesDeVoz), child: Text(tr('Ajustes de voz'))),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(tr('Velocidad de la voz'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SelectorVelocidad.deLaVoz(alCambiar: _oirVelocidad),
          const SizedBox(height: 8),
          Text(tr('También con el botón «1×» de las lecciones. Para oír algo lento una sola vez, mantén presionado su botón de sonido.'),
              style: suave),
        ],
      ),
    );
  }
}
