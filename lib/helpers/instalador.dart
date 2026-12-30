// ─────────────────────────────────────────────────────────────────────────────
// instalador.dart — Bajar la versión nueva e instalarla sin salir de la app
//
// 1. Baja el APK a la caché de la app (Red.descargar). Si se corta la conexión
//    sigue desde donde se quedó.
// 2. Comprueba que sea el oficial: su huella SHA-256 es la que publica GitHub
//    y está firmado con la misma llave que la app instalada (Instalador.kt).
// 3. Abre el instalador de Android, que pide confirmar. La primera vez Android
//    pide permiso para que Meizi Hanzi instale apps.
//
// Hay uno solo ([Instalador.unico]): la descarga sigue aunque salgas de
// Ajustes. Solo en el APK de GitHub para Android (Actualizaciones.disponible).
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../plataforma/red.dart';
import 'actualizaciones.dart';

enum FaseInstalador { espera, bajando, comprobando, lista, falla }

enum FallaInstalador {
  conexion,
  espacio,

  /// El archivo llegó dañado o no es el oficial (ya se borró).
  archivo,

  /// Android no dejó guardar o abrir el archivo.
  sistema,
}

enum ResultadoInstalar { abierto, sinPermiso, falla }

class Instalador extends ChangeNotifier {
  Instalador._();

  static final Instalador unico = Instalador._();

  static const _canal = MethodChannel('hanzi_dojo/instalar');

  /// Cuántas veces seguidas se intenta sin que avance nada.
  static const intentos = 3;

  /// Cómo se baja y cuánto se espera entre intentos (se cambia en las pruebas).
  @visibleForTesting
  static var descargar = Red.descargar;
  @visibleForTesting
  static var pausa = const Duration(seconds: 2);

  FaseInstalador _fase = FaseInstalador.espera;
  FaseInstalador get fase => _fase;

  FallaInstalador? _falla;
  FallaInstalador? get falla => _falla;

  int _bajados = 0;
  int get bajados => _bajados;

  /// De qué versión se está hablando.
  String? _version;

  ControlDescarga? _control;
  Future<void>? _tarea;

  bool get ocupado => _fase == FaseInstalador.bajando || _fase == FaseInstalador.comprobando;

  static String _archivo(VersionNueva nueva) => 'Meizi_Hanzi_${nueva.version}.apk';

  void _poner(FaseInstalador fase, {FallaInstalador? falla}) {
    _fase = fase;
    _falla = falla;
    notifyListeners();
  }

  /// Al mostrar el aviso: ¿[nueva] ya está bajada de antes? (Al dar el permiso
  /// de instalar, algunos Android cierran la app).
  Future<void> revisar(VersionNueva nueva) async {
    if (ocupado) return;
    if (_version != nueva.version) {
      _version = nueva.version;
      _fase = FaseInstalador.espera;
      _falla = null;
    }
    final previo = await _preparar(nueva);
    if (ocupado || _version != nueva.version) return;
    if (previo != null && previo.lista) {
      _poner(FaseInstalador.lista);
    } else if (_fase == FaseInstalador.lista) {
      _poner(FaseInstalador.espera); // el sistema vació la caché
    }
  }

  /// Baja [nueva] y la comprueba; al terminar, [fase] dice cómo quedó.
  Future<void> bajar(VersionNueva nueva) async {
    if (ocupado) return;
    _version = nueva.version;
    _bajados = 0;
    final control = _control = ControlDescarga();
    _poner(FaseInstalador.bajando);
    await _tarea; // la que se canceló, hasta que suelte el archivo
    if (control.cancelada) return;
    await (_tarea = _bajar(nueva, control));
  }

  Future<void> _bajar(VersionNueva nueva, ControlDescarga control) async {
    void terminar(FaseInstalador fase, {FallaInstalador? falla}) {
      if (!control.cancelada) _poner(fase, falla: falla);
    }

    final previo = await _preparar(nueva);
    final tamano = nueva.tamano, huella = nueva.sha256;
    if (previo == null || tamano == null || huella == null) {
      return terminar(FaseInstalador.falla, falla: FallaInstalador.sistema);
    }
    if (previo.lista) return terminar(FaseInstalador.lista);

    var sinAvanzar = 0;
    while (true) {
      final antes = _bajados;
      final r = await descargar(nueva.descarga, previo.ruta, tamano: tamano, control: control, avance: (n) {
        final cambia = n * 100 ~/ tamano != _bajados * 100 ~/ tamano;
        _bajados = n;
        if (cambia && !control.cancelada) notifyListeners();
      });
      if (control.cancelada || r == ResultadoDescarga.cancelada) return;
      if (r == ResultadoDescarga.completa) break;
      if (r == ResultadoDescarga.sinEspacio) {
        return terminar(FaseInstalador.falla, falla: FallaInstalador.espacio);
      }
      sinAvanzar = _bajados > antes ? 1 : sinAvanzar + 1;
      if (sinAvanzar >= intentos) return terminar(FaseInstalador.falla, falla: FallaInstalador.conexion);
      await Future<void>.delayed(pausa);
      if (control.cancelada) return;
    }

    terminar(FaseInstalador.comprobando);
    final bien = await _pedir<bool>('comprobar', {'archivo': _archivo(nueva), 'sha256': huella});
    terminar(
      bien == true ? FaseInstalador.lista : FaseInstalador.falla,
      falla: switch (bien) { true => null, false => FallaInstalador.archivo, null => FallaInstalador.sistema },
    );
  }

  /// Deja de bajar. Lo que ya bajó se queda, por si se retoma.
  void cancelar() {
    if (_fase != FaseInstalador.bajando) return;
    _control?.cancelar();
    _poner(FaseInstalador.espera);
  }

  /// Abre el instalador de Android con la versión ya bajada.
  Future<ResultadoInstalar> instalar(VersionNueva nueva) async {
    switch (await _pedir<String>('instalar', {'archivo': _archivo(nueva)})) {
      case 'abierto':
        return ResultadoInstalar.abierto;
      case 'sinPermiso':
        return ResultadoInstalar.sinPermiso;
      case 'noEsta': // el sistema vació la caché
        _poner(FaseInstalador.espera);
        return ResultadoInstalar.falla;
      default:
        _poner(FaseInstalador.falla, falla: FallaInstalador.sistema);
        return ResultadoInstalar.falla;
    }
  }

  /// Abre el ajuste de Android «Instalar apps desconocidas» de Meizi Hanzi.
  /// true si al volver ya hay permiso; si no, el aviso ofrece el navegador.
  Future<bool> pedirPermiso() async {
    final si = await _pedir<bool>('permiso') ?? false;
    if (!si) _poner(FaseInstalador.falla, falla: FallaInstalador.sistema);
    return si;
  }

  /// «Ahora no»: borra lo que se haya bajado.
  Future<void> olvidar() async {
    if (ocupado) return;
    _poner(FaseInstalador.espera);
    await _pedir<bool>('borrar');
  }

  Future<({String ruta, bool lista})?> _preparar(VersionNueva nueva) async {
    final r = await _pedir<Map<Object?, Object?>>('preparar', {'archivo': _archivo(nueva)});
    final ruta = r?['ruta'];
    return ruta is String ? (ruta: ruta, lista: r?['lista'] == true) : null;
  }

  /// null si no se pudo (o en las pruebas, donde no hay Android).
  static Future<T?> _pedir<T>(String metodo, [Map<String, Object?>? datos]) async {
    try {
      return await _canal.invokeMethod<T>(metodo, datos);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @visibleForTesting
  void reiniciar() {
    _control?.cancelar();
    _control = null;
    _tarea = null;
    _version = null;
    _bajados = 0;
    _poner(FaseInstalador.espera);
  }
}
