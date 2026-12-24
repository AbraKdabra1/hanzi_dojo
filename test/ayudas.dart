// Lo que usan varias pruebas.

import 'package:hanzi_dojo/datos/base_datos.dart';

/// Deja terminadas las unidades del camino hasta [hasta] (todas, si no se
/// dice). Sin camino pendiente, «Continuar» da además cosas nuevas por nivel.
Future<void> terminarCamino(BaseDatos base, {int hasta = 999}) => base.db.execute('''
      INSERT INTO progreso_unidades (unidad, pasos, terminada, saltada, ultima_vez)
      SELECT id, 63, 1790000000 + id, 0, 1790000000 + id FROM c.unidades WHERE id <= $hasta
    ''');
