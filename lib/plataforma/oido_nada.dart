// Donde no se reconoce la voz (la web; ver oido.dart).

import '../helpers/oido.dart';
import '../helpers/tono_voz.dart';
import 'oido.dart';

Oido crear() => _SinOido();

class _SinOido implements Oido {
  @override
  bool get sePuede => false;

  @override
  Future<void> preparar() async {}

  @override
  Future<LoOido?> escuchar(VozGrabada voz) async => null;
}
