// ─────────────────────────────────────────────────────────────────────────────
// textos_en.dart — La interfaz en inglés
//
// Clave: el texto en español tal como está en el código (dentro de tr()).
// Valor: el mismo texto en inglés, con los mismos {0}, {1}…
// test/idioma_test.dart revisa que ningún texto de tr() se quede sin traducir.
// ─────────────────────────────────────────────────────────────────────────────

const textosEn = <String, String>{
  'El archivo es demasiado grande (máximo 20 MB).':
      'The file is too large (20 MB maximum).',
  'Los PDF todavía no se pueden abrir. Por ahora: TXT o EPUB.':
      'PDFs can\'t be opened yet. For now: TXT or EPUB.',
  'Mi libro':
      'My book',
  'No encontré texto en chino en este archivo.':
      'I couldn\'t find any Chinese text in this file.',
  'Parte {0}':
      'Part {0}',
  'Texto':
      'Text',
  'El archivo está dañado o no es un EPUB.':
      'The file is damaged or isn\'t an EPUB.',
  'Este archivo no es un EPUB.':
      'This file isn\'t an EPUB.',
  'Este EPUB tiene protección (DRM) y no se puede leer.':
      'This EPUB is DRM-protected and can\'t be read.',
  'Capítulo {0}':
      'Chapter {0}',
  'Fuera de HSK':
      'Not in HSK',
  'Texto que pegaste.':
      'Text you pasted.',
  'Agregado por ti desde «{0}».':
      'Added by you from "{0}".',
  'Tonos (sílabas)':
      'Tones (syllables)',
  'Tonos (palabras)':
      'Tones (words)',
  'Escucha':
      'Listening',
  'Pinyin':
      'Pinyin',
  'Vocabulario':
      'Vocabulary',
  'alto y plano':
      'high and level',
  'sube':
      'rising',
  'baja y sube':
      'dipping',
  'baja':
      'falling',
  'neutro':
      'neutral',
  'Familia del radical {0}':
      'Radical {0} family',
  'Radicales Kangxi':
      'Kangxi radicals',
  'Práctica libre':
      'Free practice',
  'El archivo es demasiado grande para ser un respaldo.':
      'The file is too large to be a backup.',
  'Este archivo no es un respaldo de Meizi Hanzi.':
      'This file isn\'t a Meizi Hanzi backup.',
  'El respaldo está dañado (versión desconocida).':
      'The backup is damaged (unknown version).',
  'Este respaldo viene de una versión más nueva de Meizi Hanzi. Actualiza la app para importarlo.':
      'This backup comes from a newer version of Meizi Hanzi. Update the app to import it.',
  'El respaldo está dañado (ajustes).':
      'The backup is damaged (settings).',
  'El respaldo está dañado ({0}).':
      'The backup is damaged ({0}).',
  'La primera vez se descarga el diccionario (15 MB). Después funciona sin internet.':
      'The first time, the dictionary is downloaded (15 MB). After that it works offline.',
  'No se pudo abrir la base de datos.\n\n{0}':
      'The database couldn\'t be opened.\n\n{0}',
  'No se pudo {0}: {1}':
      'Couldn\'t {0}: {1}',
  'exportar':
      'export',
  'Respaldo guardado: {0}':
      'Backup saved: {0}',
  'importar':
      'import',
  '\nCreado: {0}':
      '\nCreated: {0}',
  '¿Importar este respaldo?':
      'Import this backup?',
  '{0}{1}\nTrae {2} caracteres y {3} repasos.\n\nReemplazará tu progreso actual ({4} caracteres). Antes se guarda una copia, por si quieres deshacerlo.':
      '{0}{1}\nIt has {2} characters and {3} reviews.\n\nIt will replace your current progress ({4} characters). A copy is saved first, in case you want to undo it.',
  'Importar':
      'Import',
  'Progreso importado':
      'Progress imported',
  'deshacer la importación':
      'undo the import',
  '¿Deshacer la importación?':
      'Undo the import?',
  'Tu progreso volverá a como estaba antes de la última importación.':
      'Your progress will go back to how it was before the last import.',
  'Deshacer':
      'Undo',
  'Listo: volviste a tu progreso anterior.':
      'Done: you\'re back to your previous progress.',
  'Sin permiso de notificaciones no puedo recordarte. Actívalo en los ajustes del teléfono.':
      'Without notification permission I can\'t remind you. Turn it on in your phone\'s settings.',
  '¿A qué hora te recuerdo?':
      'What time should I remind you?',
  'Ajustes':
      'Settings',
  'Apariencia':
      'Appearance',
  'El modo oscuro «tinta» descansa la vista de noche y, en pantallas OLED, gasta bastante menos batería.':
      'The dark "ink" mode is easier on the eyes at night and, on OLED screens, uses much less battery.',
  'Automática':
      'Automatic',
  'Clara':
      'Light',
  'Oscura':
      'Dark',
  'Los significados y ejemplos también cambian de idioma.':
      'Meanings and examples change language too.',
  'Automático':
      'Automatic',
  'Tu hábito':
      'Your habit',
  'Recordatorio diario':
      'Daily reminder',
  'Un aviso al día, solo si aún no cumples tu meta.':
      'One reminder a day, only if you haven\'t reached your goal yet.',
  'Todos los días a las {0} (si aún no cumples tu meta).':
      'Every day at {0} (if you haven\'t reached your goal yet).',
  'Cambiar hora ({0})':
      'Change time ({0})',
  'Caracteres nuevos por día':
      'New characters per day',
  'Práctica con audio':
      'Audio practice',
  'Palabras nuevas por día':
      'New words per day',
  'Acomodar mis trazos a la caligrafía':
      'Snap my strokes to calligraphy',
  'Cada trazo correcto se transforma, con un rebote suave, en la forma exacta del pincel. Apágalo si prefieres ver tu trazo tal cual.':
      'Each correct stroke turns, with a gentle bounce, into the exact brush shape. Turn it off if you\'d rather see your stroke as drawn.',
  '120 Hz solo cuando hace falta y cuánto gasta la app':
      '120 Hz only when needed, and how much the app uses',
  'Tus datos':
      'Your data',
  'Tu progreso vive solo en este teléfono. Exporta un respaldo para no perderlo si cambias de teléfono o lo reinicias.':
      'Your progress lives only on this phone. Export a backup so you don\'t lose it if you change or reset your phone.',
  'Tu progreso vive solo en este navegador. Exporta un respaldo para no perderlo si borras los datos del navegador o cambias de equipo.':
      'Your progress lives only in this browser. Export a backup so you don\'t lose it if you clear the browser\'s data or switch devices.',
  'Exportar progreso':
      'Export progress',
  'Guarda un archivo .meizi donde elijas':
      'Save a .meizi file wherever you like',
  'Importar progreso':
      'Import progress',
  'Reemplaza tu progreso por el de un respaldo':
      'Replace your progress with a backup',
  'Deshacer la última importación':
      'Undo the last import',
  'Vuelve al progreso que tenías antes':
      'Go back to the progress you had before',
  'Reportar un problema o sugerir algo':
      'Report a problem or suggest something',
  'Batería y fluidez':
      'Battery and smoothness',
  'Fluidez de la pantalla':
      'Screen smoothness',
  'Una pantalla a 120 Hz se ve más fluida, pero gasta más batería aunque nada se mueva.':
      'A 120 Hz screen looks smoother, but uses more battery even when nothing moves.',
  'Automática (recomendada)':
      'Automatic (recommended)',
  '120 Hz solo mientras tocas o algo se desplaza; al quedarse quieta la pantalla, el teléfono baja la tasa.':
      '120 Hz only while you touch or something scrolls; when the screen is still, the phone lowers the rate.',
  'Siempre al máximo':
      'Always at maximum',
  '120 Hz todo el tiempo. Gasta más.':
      '120 Hz all the time. Uses more battery.',
  'Qué hace la app para ahorrar':
      'What the app does to save battery',
  'Batería':
      'Battery',
  'Corriente':
      'Current',
  '{0} mA':
      '{0} mA',
  'A este ritmo baja':
      'At this rate it drops',
  '{0} % por hora':
      '{0} % per hour',
  'Temperatura':
      'Temperature',
  'Pantalla':
      'Screen',
  '{0} Hz':
      '{0} Hz',
  'Consumo ahora':
      'Usage now',
  'No se pudo leer la batería en este teléfono.':
      'The battery couldn\'t be read on this phone.',
  'Desconecta el cargador para ver cuánto gasta.':
      'Unplug the charger to see how much it uses.',
  'Tu teléfono no informa la corriente; queda el porcentaje.':
      'Your phone doesn\'t report the current; only the percentage is available.',
  'Incluye todo el teléfono (pantalla, señal, otras apps), no solo Meizi Hanzi.':
      'This includes the whole phone (screen, signal, other apps), not just Meizi Hanzi.',
  'Medir mi consumo':
      'Measure my usage',
  'Enciéndelo, desconecta el cargador y usa la app como siempre (por ejemplo, una práctica de 10 minutos). Al volver aquí verás el promedio. Lee la batería cada 15 s solo con la app abierta.':
      'Turn it on, unplug the charger and use the app as usual (for example, a 10-minute practice). When you come back here you\'ll see the average. It reads the battery every 15 s, only while the app is open.',
  'Midiendo desde las {0}. Sigue usando la app y vuelve aquí.':
      'Measuring since {0}. Keep using the app and come back here.',
  'Tiempo medido':
      'Time measured',
  '{0} min':
      '{0} min',
  'Corriente promedio':
      'Average current',
  'Equivale a bajar':
      'Equivalent to dropping',
  'Bajó la batería':
      'Battery dropped',
  '{0} puntos':
      '{0} points',
  'El teléfono estuvo cargando: esta medición no sirve. Reiníciala.':
      'The phone was charging: this measurement isn\'t valid. Restart it.',
  'Empezar a medir':
      'Start measuring',
  'Reiniciar':
      'Restart',
  'Terminar':
      'Finish',
  'Agregar un libro':
      'Add a book',
  'Abrir un archivo':
      'Open a file',
  'TXT (UTF-8 o GBK) o EPUB sin protección':
      'TXT (UTF-8 or GBK) or DRM-free EPUB',
  'Pegar un texto':
      'Paste a text',
  'Un artículo, un cuento, la letra de una canción…':
      'An article, a story, song lyrics…',
  'Tus libros se quedan solo en este teléfono. La app calcula el pinyin y estima su nivel HSK.':
      'Your books stay only on this phone. The app works out the pinyin and estimates the HSK level.',
  'No se pudo abrir el selector de archivos: {0}':
      'The file picker couldn\'t be opened: {0}',
  'Título (opcional)':
      'Title (optional)',
  'Texto en chino':
      'Chinese text',
  'Cancelar':
      'Cancel',
  'Agregar':
      'Add',
  'Preparando tu libro…':
      'Preparing your book…',
  'más difícil que HSK 7-9':
      'harder than HSK 7-9',
  'nivel estimado {0}':
      'estimated level {0}',
  'Agregado: {0} · {1} capítulos · {2}':
      'Added: {0} · {1} chapters · {2}',
  'No se pudo agregar el libro: {0}':
      'The book couldn\'t be added: {0}',
  '¿Borrar este libro?':
      'Delete this book?',
  '«{0}» se borrará del teléfono, con lo que llevas leído. Tu archivo original no se toca.':
      '"{0}" will be deleted from the phone, along with your reading progress. Your original file isn\'t touched.',
  'Borrar':
      'Delete',
  'Leer':
      'Read',
  'Libros graduados por nivel HSK':
      'Graded books by HSK level',
  'Toca cualquier carácter para ver su significado y practicarlo. Los nombres propios van subrayados.':
      'Tap any character to see its meaning and practice it. Proper names are underlined.',
  'MIS LIBROS':
      'MY BOOKS',
  'Agrega tus propios textos en chino: archivos TXT o EPUB sin protección, o un texto que pegues. Se quedan solo en tu teléfono.':
      'Add your own Chinese texts: TXT files, DRM-free EPUBs, or text you paste. They stay only on your phone.',
  ' · más difícil que HSK 7-9':
      ' · harder than HSK 7-9',
  ' · {0} aprox.':
      ' · about {0}',
  'Opciones':
      'Options',
  'No se pudo preparar la imagen: {0}':
      'The image couldn\'t be prepared: {0}',
  'Aprendo chino con Meizi Hanzi · 梅字':
      'I\'m learning Chinese with Meizi Hanzi · 梅字',
  'No se pudo abrir el menú para compartir.':
      'The share menu couldn\'t be opened.',
  'Imagen guardada: {0}':
      'Image saved: {0}',
  'Guardar':
      'Save',
  'Compartir':
      'Share',
  'Logro desbloqueado':
      'Achievement unlocked',
  'día seguido practicando':
      'day in a row practicing',
  'días seguidos practicando':
      'days in a row practicing',
  '{0} de {1} de {2}':
      '{1} {0}, {2}',
  'Aprende a escribir chino · gratis y de código abierto':
      'Learn to write Chinese · free and open source',
  'Código de Meizi Hanzi':
      'Meizi Hanzi code',
  'Software libre: puedes usarlo, estudiarlo, modificarlo y compartirlo. Las versiones modificadas que se distribuyan deben seguir siendo libres y publicar su código. Código fuente: github.com/AbraKdabra1/hanzi_dojo.':
      'Free software: you can use, study, modify and share it. Modified versions that are distributed must remain free and publish their code. Source code: github.com/AbraKdabra1/hanzi_dojo.',
  'Niveles HSK 3.0':
      'HSK 3.0 levels',
  'Lista oficial de caracteres del estándar GF 0025-2021 (Ministerio de Educación de China), tomada de github.com/ivankra/hsk30.':
      'Official character list of the GF 0025-2021 standard (Ministry of Education of China), taken from github.com/ivankra/hsk30.',
  'Trazos y orden de trazos':
      'Strokes and stroke order',
  'Make Me a Hanzi (github.com/skishore/makemeahanzi), derivado de las fuentes Arphic PL KaitiM GB y UKai.':
      'Make Me a Hanzi (github.com/skishore/makemeahanzi), derived from the Arphic PL KaitiM GB and UKai fonts.',
  'Arphic Public License':
      'Arphic Public License',
  'Lecturas':
      'Readings',
  'Lista HSK 3.0 y Make Me a Hanzi (dictionary.txt, basado en Unihan y CJKlib).':
      'HSK 3.0 list and Make Me a Hanzi (dictionary.txt, based on Unihan and CJKlib).',
  'Significados':
      'Meanings',
  'CC-CEDICT (cc-cedict.org). Los significados en español son una traducción de esos datos, generada con ayuda de IA y revisable.':
      'CC-CEDICT (cc-cedict.org). The Spanish meanings are a translation of that data, made with AI help and open to review.',
  'Radicales':
      'Radicals',
  'Unihan (Unicode), campo kRSUnicode: radical Kangxi de cada carácter.':
      'Unihan (Unicode), kRSUnicode field: the Kangxi radical of each character.',
  'Unicode License v3':
      'Unicode License v3',
  'Oraciones de ejemplo':
      'Example sentences',
  'Tatoeba (tatoeba.org), vía github.com/krmanik/chinese-example-sentences. Traducción al español generada con ayuda de IA a partir del chino.':
      'Tatoeba (tatoeba.org), via github.com/krmanik/chinese-example-sentences. English translations from Tatoeba; Spanish translations made from the Chinese with AI help.',
  'Libros de «Leer»':
      '"Read" books',
  'Historias clásicas chinas de dominio público, contadas de nuevo para Meizi Hanzi (HSK 1 a 5). Textos originales del Zengguang Xianwen y poemas Tang tomados de github.com/chinese-poetry/chinese-poetry. Traducciones al español escritas para la app.':
      'Public-domain classic Chinese stories, retold for Meizi Hanzi (HSK 1 to 5). Original texts of the Zengguang Xianwen and Tang poems taken from github.com/chinese-poetry/chinese-poetry. Spanish translations written for the app.',
  'MIT (textos clásicos)':
      'MIT (classic texts)',
  'Tradicional → simplificado':
      'Traditional → simplified',
  'OpenCC (github.com/BYVoid/OpenCC): para consultar los caracteres de libros propios escritos en caracteres tradicionales.':
      'OpenCC (github.com/BYVoid/OpenCC): to look up characters in your own books written in traditional characters.',
  'Apache 2.0':
      'Apache 2.0',
  'Pronunciación (audio)':
      'Pronunciation (audio)',
  'Grabaciones de hablantes nativos del proyecto audio-cmn (github.com/hugolpz/audio-cmn): sílabas con la voz de Chen Wang y palabras HSK con la voz de Yue Tan (Shtooka). Recortadas, con volumen igualado y convertidas a Opus para la app.':
      'Native-speaker recordings from the audio-cmn project (github.com/hugolpz/audio-cmn): syllables voiced by Chen Wang and HSK words voiced by Yue Tan (Shtooka). Trimmed, volume-matched and converted to Opus for the app.',
  'Tipografía':
      'Typeface',
  'Noto Sans SC (Google), recortada a los caracteres de la app.':
      'Noto Sans SC (Google), subset to the app\'s characters.',
  'SIL Open Font License 1.1':
      'SIL Open Font License 1.1',
  'Rama de ciruelo (梅花)':
      'Plum branch (梅花)',
  'Ilustración original al estilo de la pintura china a tinta, dibujada por código para Meizi Hanzi (lib/painters/rama_ciruelo.dart).':
      'Original illustration in the style of Chinese ink painting, drawn in code for Meizi Hanzi (lib/painters/rama_ciruelo.dart).',
  'Créditos y licencias':
      'Credits and licenses',
  'Código: GPL-3.0 o posterior.\nDatos: CC-CEDICT, Make Me a Hanzi, Unihan, HSK 3.0, Tatoeba.':
      'Code: GPL-3.0 or later.\nData: CC-CEDICT, Make Me a Hanzi, Unihan, HSK 3.0, Tatoeba.',
  'Ver licencias completas':
      'View full licenses',
  'Informe copiado. Pégalo en tu reporte.':
      'Log copied. Paste it into your report.',
  '¿Borrar el informe?':
      'Clear the log?',
  'Se borrarán todos los errores guardados.':
      'All saved errors will be deleted.',
  'Informe de errores':
      'Error log',
  'Reportar un problema':
      'Report a problem',
  'Copiar informe':
      'Copy log',
  'Si algo falla, la app guarda aquí los detalles. Nada se envía solo: si quieres reportarlo, cópialo y pégalo en tu reporte.':
      'If something fails, the app saves the details here. Nothing is sent automatically: if you want to report it, copy it and paste it into your report.',
  'Sin errores registrados':
      'No errors logged',
  'Todo ha funcionado bien hasta ahora.':
      'Everything has worked fine so far.',
  'Carácter':
      'Character',
  'Significado':
      'Meaning',
  'No encontré grabaciones para este nivel':
      'I couldn\'t find recordings for this level',
  '¿Qué significa?':
      'What does it mean?',
  '¿Cuál escuchaste?':
      'Which one did you hear?',
  'Mi progreso':
      'My progress',
  'caracteres estudiados':
      'characters studied',
  'repasos para hoy':
      'reviews for today',
  'día seguido':
      'day in a row',
  'días seguidos':
      'days in a row',
  'racha más larga':
      'longest streak',
  'minutos esta semana':
      'minutes this week',
  'Cuando practiques, aquí verás tu calendario, tu racha y los caracteres y trazos que más te cuestan.':
      'Once you practice, you\'ll see your calendar, your streak and the characters and strokes you find hardest here.',
  'Tu calendario':
      'Your calendar',
  'Últimos 7 días':
      'Last 7 days',
  'Precisión (últimos 30 días)':
      'Accuracy (last 30 days)',
  'Los que más te cuestan':
      'The ones you find hardest',
  'Los trazos que más fallas':
      'The strokes you miss most',
  'Práctica con audio (últimos 30 días)':
      'Audio practice (last 30 days)',
  '{0} % de {1}':
      '{0} % of {1}',
  'Tonos que confundes':
      'Tones you mix up',
  'Oyes el {0}.º y eliges el {1}.º ({2} veces)':
      'You hear tone {0} and choose tone {1} ({2} times)',
  '{0} · {1} · {2} min':
      '{0} · {1} · {2} min',
  '1 repaso':
      '1 review',
  '{0} repasos':
      '{0} reviews',
  'Menos ':
      'Less ',
  '  Más':
      '  More',
  '{0} · {1} repasos · {2} min':
      '{0} · {1} reviews · {2} min',
  'Hoy aún no practicas.':
      'You haven\'t practiced today yet.',
  'Hoy: {0} repasos en {1} min.':
      'Today: {0} reviews in {1} min.',
  '{0} de tus repasos sin ningún trazo fallado':
      '{0} of your reviews with no missed strokes',
  '{0} trazos fallados en promedio · {1}':
      '{0} missed strokes on average · {1}',
  '{0} · trazo {1}{2}':
      '{0} · stroke {1}{2}',
  ' de {0}':
      ' of {0}',
  'Fallado {0} veces{1}':
      'Missed {0} times{1}',
  ' ({0} al revés)':
      ' ({0} backwards)',
  'Reportar un error en este carácter':
      'Report an error in this character',
  'Carácter {0} ({1}) · {2}':
      'Character {0} ({1}) · {2}',
  'Reiniciar trazos':
      'Clear strokes',
  'Ejemplos':
      'Examples',
  'Radical {0} {1}':
      'Radical {0} {1}',
  'escritura oficial':
      'official writing list',
  'Escribe el carácter trazo por trazo':
      'Write the character stroke by stroke',
  'Sin errores':
      'No mistakes',
  '1 error de trazo':
      '1 stroke mistake',
  '{0} errores de trazo':
      '{0} stroke mistakes',
  'Nuevos: {0} · Repasados: {1}':
      'New: {0} · Reviewed: {1}',
  'Volver':
      'Back',
  'Cumpliste tu meta de caracteres nuevos por hoy':
      'You reached your new-character goal for today',
  '{0}\n\nPuedes seguir con más nuevos o volver mañana para tus repasos.':
      '{0}\n\nYou can keep going with more new ones or come back tomorrow for your reviews.',
  'Estudiar más':
      'Study more',
  'Práctica terminada':
      'Practice finished',
  'No hay nada pendiente aquí':
      'Nothing pending here',
  '{0}\n\nTerminaste los nuevos y los repasos de este grupo por ahora.':
      '{0}\n\nYou\'ve finished the new ones and the reviews in this group for now.',
  'Aún no hay ejemplos para este carácter.':
      'No examples for this character yet.',
  'EN  {0}':
      'ES  {0}',
  'Radical {0}':
      'Radical {0}',
  '1 trazo':
      '1 stroke',
  '{0} trazos':
      '{0} strokes',
  'caracteres HSK de la familia que ya estudiaste':
      'HSK characters in this family you\'ve studied',
  'Practicar radical':
      'Practice radical',
  'Estudiar familia':
      'Study family',
  'Ningún carácter HSK usa este radical.':
      'No HSK character uses this radical.',
  'Mostrar caracteres fuera de HSK ({0})':
      'Show characters outside HSK ({0})',
  'Poco comunes; útiles para leer, no para el examen':
      'Uncommon; useful for reading, not for the exam',
  'Tu protector de racha cubrió el día que no practicaste. Hay uno por semana.':
      'Your streak shield covered the day you didn\'t practice. You get one per week.',
  'Tus protectores de racha cubrieron {0} días.':
      'Your streak shields covered {0} days.',
  '¡Meta del día cumplida! {0} de {1}':
      'Daily goal reached! {0} of {1}',
  'Ajustes y créditos':
      'Settings and credits',
  'Practicar':
      'Practice',
  'Meta de hoy cumplida':
      'Today\'s goal reached',
  'Hoy: {0} de {1}':
      'Today: {0} of {1}',
  'Libro «{0}», capítulo {1} · párrafo «{2}»':
      'Book "{0}", chapter {1} · paragraph "{2}"',
  'Capítulo {0} leído':
      'Chapter {0} read',
  'Capítulo leído':
      'Chapter read',
  'Terminé este capítulo':
      'I finished this chapter',
  'Siguiente: {0}':
      'Next: {0}',
  'Capítulo {0} de {1}':
      'Chapter {0} of {1}',
  'Traducción':
      'Translation',
  'Tamaño de letra':
      'Text size',
  'Palabras de este capítulo':
      'Words in this chapter',
  'Mis libros':
      'My books',
  'Empezar a leer':
      'Start reading',
  'Leer otra vez':
      'Read again',
  'Seguir: capítulo {0}':
      'Continue: chapter {0}',
  'Adaptado':
      'Adapted',
  'Texto original':
      'Original text',
  'Texto pegado':
      'Pasted text',
  'Si dominas {0}, ya conoces el {1} % de sus {2} caracteres (contando las palabras que se explican en cada capítulo).':
      'If you master {0}, you already know {1} % of its {2} characters (counting the words explained in each chapter).',
  'Nivel estimado: más difícil que HSK 7-9. Aun dominando todo el HSK conocerías el {0} % de sus {1} caracteres. El pinyin es automático y puede fallar en caracteres con varias lecturas.':
      'Estimated level: harder than HSK 7-9. Even mastering all of HSK you\'d know {0} % of its {1} characters. The pinyin is automatic and may be wrong for characters with several readings.',
  'Nivel estimado: {0}. Si lo dominas, conoces el {1} % de sus {2} caracteres. El pinyin es automático y puede fallar en caracteres con varias lecturas.':
      'Estimated level: {0}. If you master it, you know {1} % of its {2} characters. The pinyin is automatic and may be wrong for characters with several readings.',
  'Logros':
      'Achievements',
  '{0} de {1}':
      '{0} of {1}',
  'Compartir mi progreso':
      'Share my progress',
  'La más larga: {0}':
      'Longest: {0}',
  'Protector de racha disponible: si un día no practicas, tu racha sigue. Hay uno por semana.':
      'Streak shield available: if you skip a day, your streak survives. You get one per week.',
  'Ya usaste el protector de esta semana; vuelve el lunes.':
      'You\'ve used this week\'s shield; it comes back on Monday.',
  'Pendiente':
      'Locked',
  'No hay palabras en este nivel':
      'There are no words at this level',
  'p. ej. ni3hao3 o nǐhǎo':
      'e.g. ni3hao3 or nǐhǎo',
  'No sé':
      'I don\'t know',
  'Comprobar':
      'Check',
  'Siguiente':
      'Next',
  'Ver resultado':
      'See result',
  '¡Correcto!':
      'Correct!',
  'Casi: las sílabas están bien, revisa los tonos':
      'Almost: the syllables are right, check the tones',
  'Se lee así:':
      'It\'s read like this:',
  'Escribiste: {0}':
      'You wrote: {0}',
  'Tonos':
      'Tones',
  '{0} de 214 practicados':
      '{0} of 214 practiced',
  'Buscar: 水, 85, agua, shui…':
      'Search: 水, 85, water, shui…',
  'Estudiar':
      'Study',
  'No se pudo abrir el navegador. ':
      'The browser couldn\'t be opened. ',
  '{0}Reporte copiado: pégalo donde quieras enviarlo.':
      '{0}Report copied: paste it wherever you want to send it.',
  '¿Qué quieres contarnos?':
      'What would you like to tell us?',
  '¿Dónde?':
      'Where?',
  'El carácter, o el libro y capítulo':
      'The character, or the book and chapter',
  '¿Qué está mal?':
      'What\'s wrong?',
  '¿Qué pasó? ¿Qué esperabas?':
      'What happened? What did you expect?',
  '¿Qué dice ahora y por qué está mal?':
      'What does it say now and why is it wrong?',
  '¿Qué te gustaría?':
      'What would you like?',
  '¿Cómo debería decir? (opcional)':
      'What should it say? (optional)',
  'Adjuntar versión de la app y modelo del teléfono':
      'Attach app version and phone model',
  'Adjuntar el informe de errores':
      'Attach the error log',
  'No hay errores registrados':
      'No errors logged',
  'Los {0} más recientes':
      'The {0} most recent',
  'Esto es lo que se enviará':
      'This is what will be sent',
  'Escribe una descripción para ver el reporte.':
      'Write a description to see the report.',
  'Abrir en GitHub':
      'Open on GitHub',
  'Copiar el reporte':
      'Copy the report',
  'GitHub abre el formulario del proyecto ya lleno; para enviarlo necesitas una cuenta (es gratis). Si no tienes, copia el reporte y mándalo como prefieras.':
      'GitHub opens the project\'s form already filled in; to send it you need an account (it\'s free). If you don\'t have one, copy the report and send it however you like.',
  'Niveles HSK':
      'HSK levels',
  'Buscar: 好, hao, bueno…':
      'Search: 好, hao, good…',
  '{0} dominados':
      '{0} mastered',
  '{0} caracteres oficiales':
      '{0} official characters',
  'Sin resultados':
      'No results',
  'Lo que más confundiste: el {0}.º tono ({1}) con el {2}.º ({3}), {4} veces.':
      'What you mixed up most: tone {0} ({1}) with tone {2} ({3}), {4} times.',
  'Sílabas':
      'Syllables',
  'Palabras':
      'Words',
  'Prueba con otro nivel o con el otro modo.':
      'Try another level or the other mode.',
  '¿Qué tono escuchaste?':
      'Which tone did you hear?',
  '¿Qué tono tiene cada sílaba?':
      'Which tone does each syllable have?',
  'Era el {0}.º tono':
      'It was tone {0}',
  'Era {0}':
      'It was {0}',
  '{0}.º tono':
      'Tone {0}',
  '{0}.º':
      '{0}',
  '1.ª sílaba':
      '1st syllable',
  '2.ª sílaba':
      '2nd syllable',
  'otra vez hoy':
      'again today',
  'mañana':
      'tomorrow',
  'en {0} días':
      'in {0} days',
  'en un mes':
      'in a month',
  'en {0} meses':
      'in {0} months',
  '{0} repasadas · {1} nuevas':
      '{0} reviewed · {1} new',
  'Listas las palabras nuevas de hoy':
      'Today\'s new words are done',
  'Repasaste {0} y aprendiste {1}. Puedes seguir con más o volver mañana (el límite se cambia en Ajustes).':
      'You reviewed {0} and learned {1}. You can keep going or come back tomorrow (the limit can be changed in Settings).',
  '¡Vocabulario al día!':
      'Vocabulary up to date!',
  'No hay palabras por repasar ni nuevas en {0}.':
      'There are no words to review or new ones in {0}.',
  'Repasaste {0} y aprendiste {1} palabras.':
      'You reviewed {0} and learned {1} words.',
  '¿Cómo se lee y qué significa?':
      'How is it read and what does it mean?',
  'Mostrar':
      'Show',
  'En la lista oficial: {0}':
      'In the official list: {0}',
  'Escuchar pronunciación (mantén presionado para oírla lento)':
      'Listen to the pronunciation (press and hold to hear it slowly)',
  'Regresar':
      'Back',
  '   también {0}':
      '   also {0}',
  'Escuchar otra vez':
      'Listen again',
  'Escuchar más lento':
      'Listen more slowly',
  '¡Excelente oído!':
      'Excellent ear!',
  '¡Muy bien!':
      'Very good!',
  'Vas por buen camino':
      'You\'re on the right track',
  'Cada ronda entrena el oído':
      'Every round trains your ear',
  '{0}\n{1} de {2}':
      '{0}\n{1} of {2}',
  'Otra ronda':
      'Another round',
  'Al revés: empieza donde inicia la flecha':
      'Backwards: start where the arrow begins',
  '¡Logro desbloqueado!':
      'Achievement unlocked!',
  '¡{0} logros nuevos!':
      '{0} new achievements!',
  '¡Seguir!':
      'Keep going!',
  'Ocultar traducción':
      'Hide translation',
  'Ver traducción':
      'Show translation',
  'aquí; en el diccionario: {0}':
      'here; in the dictionary: {0}',
  'Nuevo para ti':
      'New to you',
  'Ya lo estudias':
      'You\'re studying it',
  'Este carácter no está en la base de la app.':
      'This character isn\'t in the app\'s database.',
  'Practicar su escritura':
      'Practice writing it',
  'Reportar un error':
      'Report an error',
  '{0} · carácter {1}':
      '{0} · character {1}',
  'Texto o traducción de un libro':
      'A book\'s text or translation',
  'Difícil':
      'Hard',
  'Medio':
      'Good',
  'Fácil':
      'Easy',
  'Un error de la app':
      'An app bug',
  'Un error en el contenido':
      'A content error',
  'Una sugerencia':
      'A suggestion',
  'Ejemplo':
      'Example',
  'Orden o forma de los trazos':
      'Stroke order or shape',
  'Otro':
      'Other',
  '{0} completo':
      '{0} complete',
  'Estudia todos los caracteres de {0}':
      'Study every character in {0}',
  'Primer trazo':
      'First stroke',
  'Estudia tu primer carácter':
      'Study your first character',
  'Una semana':
      'One week',
  'Practica 7 días seguidos':
      'Practice 7 days in a row',
  'Un mes':
      'One month',
  'Practica 30 días seguidos':
      'Practice 30 days in a row',
  'Cien días':
      'A hundred days',
  'Practica 100 días seguidos':
      'Practice 100 days in a row',
  'Constancia':
      'Consistency',
  'Cumple tu meta diaria 7 días':
      'Reach your daily goal on 7 days',
  'Cien caracteres':
      'A hundred characters',
  'Estudia 100 caracteres':
      'Study 100 characters',
  'Quinientos caracteres':
      'Five hundred characters',
  'Estudia 500 caracteres':
      'Study 500 characters',
  'Mil caracteres':
      'A thousand characters',
  'Estudia 1,000 caracteres':
      'Study 1,000 characters',
  'Los 3,000':
      'All 3,000',
  'Estudia los 3,000 caracteres HSK':
      'Study all 3,000 HSK characters',
  'Cien palabras':
      'A hundred words',
  'Aprende 100 palabras del vocabulario':
      'Learn 100 vocabulary words',
  'Mil palabras':
      'A thousand words',
  'Aprende 1,000 palabras del vocabulario':
      'Learn 1,000 vocabulary words',
  'Oído fino':
      'Sharp ear',
  'Acierta 10 tonos seguidos':
      'Get 10 tones right in a row',
  'Primer libro':
      'First book',
  'Termina un libro de «Leer»':
      'Finish a "Read" book',
  'Biblioteca completa':
      'Whole library',
  'Termina los libros de «Leer»':
      'Finish all the "Read" books',
  'Mil repasos':
      'A thousand reviews',
  'Haz 1,000 repasos y ejercicios':
      'Do 1,000 reviews and exercises',
  'Meizi Hanzi (código de la app)':
      'Meizi Hanzi (app code)',
  'CC-CEDICT (significados)':
      'CC-CEDICT (meanings)',
  'Make Me a Hanzi – graphics.txt (trazos)':
      'Make Me a Hanzi – graphics.txt (strokes)',
  'Make Me a Hanzi – dictionary.txt (lecturas)':
      'Make Me a Hanzi – dictionary.txt (readings)',
  'Unihan (radicales)':
      'Unihan (radicals)',
  'Lista HSK 3.0 (ivankra/hsk30)':
      'HSK 3.0 list (ivankra/hsk30)',
  'Tatoeba (oraciones de ejemplo)':
      'Tatoeba (example sentences)',
  'Noto Color Emoji y Noto Sans Math (símbolos de la versión web)':
      'Noto Color Emoji and Noto Sans Math (web version symbols)',
  'Noto Sans SC (tipografía)':
      'Noto Sans SC (typeface)',
  'OpenCC (tradicional → simplificado)':
      'OpenCC (traditional → simplified)',
  'chinese-poetry (textos clásicos de «Leer»)':
      'chinese-poetry (classic texts in "Read")',
  'audio-cmn (grabaciones de pronunciación)':
      'audio-cmn (pronunciation recordings)',
  'progreso':
      'progress',
  'historial':
      'history',
  'lectura':
      'reading',
  'ejercicios':
      'exercises',
  'logros':
      'achievements',
  'protecciones':
      'streak shields',
  'vocabulario':
      'vocabulary',
  'Vibrar al trazar':
      'Vibrate when writing',
  'Un toque corto con cada trazo correcto y uno más marcado al equivocarte.':
      'A short tap with each correct stroke and a firmer one when you make a mistake.',
  'Sonido de pincel':
      'Brush sound',
  'El roce del pincel sobre el papel con cada trazo correcto.':
      'The brush brushing the paper with each correct stroke.',
  'Orden de trazos':
      'Stroke order',
  'Trazo {0} de {1}':
      'Stroke {0} of {1}',
  'Repetir':
      'Replay',
  'Buscar dibujando':
      'Search by drawing',
  'Deshacer trazo':
      'Undo stroke',
  'Preparando los caracteres…':
      'Preparing the characters…',
  'Dibuja un carácter en el cuadro, de preferencia en su orden de trazos. Con cada trazo verás aquí los más parecidos.':
      'Draw a character in the box, ideally in its stroke order. With each stroke you\'ll see the closest matches here.',
  'protegido':
      'shielded',
  'sin repasos':
      'no reviews',
  ' · cargando':
      ' · charging',
  'capítulo':
      'chapter',
  'capítulos':
      'chapters',
  'Lectura':
      'Reading',
  'Caracteres':
      'Characters',
  'Examen de ubicación':
      'Placement test',
  'Simulacro {0}':
      '{0} mock exam',
  'No lo sé':
      'I don\'t know',
  '¿Qué significa lo que escuchas?':
      'What does what you hear mean?',
  '¿Cómo se escribe?':
      'How is it written?',
  '¡Aprobado! (se aprueba con {0})':
      'Passed! (passing score: {0})',
  'Aún no: se aprueba con {0}':
      'Not yet: the passing score is {0}',
  '{0} de {1} correctas · {2}:{3}':
      '{0} of {1} correct · {2}:{3}',
  'Tu mejor calificación anterior: {0}':
      'Your previous best score: {0}',
  'Para repasar':
      'To review',
  'No respondiste':
      'You didn\'t answer',
  'Elegiste: {0}':
      'You chose: {0}',
  'Otro simulacro':
      'Another mock exam',
  'Tu nivel para empezar':
      'Your starting level',
  'Listo':
      'Done',
  'Simulacro HSK':
      'HSK mock exam',
  'Detener la lectura':
      'Stop reading',
  'Omitir':
      'Skip',
  'Empezar':
      'Start',
  'Aprende a escribir chino, trazo a trazo':
      'Learn to write Chinese, stroke by stroke',
  'Los 3,000 caracteres del HSK 3.0, con grabaciones de hablantes nativos. Gratis, sin anuncios y sin internet.':
      'All 3,000 HSK 3.0 characters, with recordings by native speakers. Free, ad-free and offline.',
  'Escribe con el dedo':
      'Write with your finger',
  'Repasos a tiempo':
      'Timely reviews',
  'Meta diaria':
      'Daily goal',
  'Racha':
      'Streak',
  'Un poco cada día':
      'A little every day',
  'La app te dice qué repasar y cuándo, justo antes de que lo olvides. Ponte una meta diaria y cuida tu racha: diez minutos bastan.':
      'The app tells you what to review and when, right before you forget it. Set a daily goal and keep your streak: ten minutes is enough.',
  'Tonos, escucha, vocabulario, pinyin y simulacros del examen HSK.':
      'Tones, listening, vocabulary, pinyin and HSK mock exams.',
  'Cuentos y leyendas por nivel, con pinyin, traducción y audio.':
      'Graded stories and legends, with pinyin, translation and audio.',
  'Más allá de escribir':
      'Beyond writing',
  'Todo se queda en tu teléfono: tu progreso es tuyo.':
      'Everything stays on your phone: your progress is yours.',
  'Escribe tu primer carácter':
      'Write your first character',
  '人 · rén · persona':
      '人 · rén · person',
  '¡Muy bien! Así se escribe con Meizi Hanzi. Toca «Empezar».':
      'Well done! That\'s how writing works in Meizi Hanzi. Tap «Start».',
  'Dos trazos: primero el de la izquierda, de arriba hacia abajo. Sigue la silueta.':
      'Two strokes: first the left one, from top to bottom. Follow the outline.',
  'Ver el tutorial':
      'View the tutorial',
  'Carácter del día':
      'Character of the day',
  'Un carácter al día en tu pantalla de bloqueo, para repasarlo de un vistazo. Sin sonido.':
      'One character a day on your lock screen, to review at a glance. Silent.',
  'Todos los días a las {0}, en tu pantalla de bloqueo. Sin sonido.':
      'Every day at {0}, on your lock screen. Silent.',
  'Sin permiso de notificaciones no puedo mostrarte el carácter del día. Actívalo en los ajustes del teléfono.':
      'Without notification permission I can\'t show you the character of the day. Turn it on in your phone settings.',
  'Listo: el carácter de hoy ya está en tus notificaciones.':
      'Done: today\'s character is already in your notifications.',
  '¿A qué hora te muestro el carácter del día?':
      'What time should I show you the character of the day?',
  'Seguir leyendo':
      'Keep reading',
  'Pausa':
      'Pause',
  'Párrafo {0} de {1}':
      'Paragraph {0} of {1}',
  'Velocidad {0}':
      'Speed {0}',
  'Escuchar este párrafo':
      'Listen to this paragraph',
  'Escuchar el capítulo':
      'Listen to the chapter',
  'Ya está en tu vocabulario':
      'Already in your vocabulary',
  'Al repaso':
      'Add to review',
  'Comprensión':
      'Comprehension',
  '{0} preguntas sobre lo que leíste':
      '{0} questions about what you read',
  '{0} de {1} correctas · ¡entendiste todo!':
      '{0} of {1} correct · you understood it all!',
  '{0} de {1} correctas':
      '{0} of {1} correct',
  '¿Qué entendiste?':
      'How much did you understand?',
  '¿Te está sirviendo Meizi Hanzi? Es gratis y sin anuncios; si quieres, puedes apoyarlo.':
      'Is Meizi Hanzi helping you? It\'s free and ad-free; if you\'d like, you can support it.',
  'Ver cómo':
      'See how',
  'Apoyar el proyecto':
      'Support the project',
  'Voluntario: la app es gratis y completa para todos':
      'Optional: the app is free and complete for everyone',
  'No se pudo abrir el navegador.':
      'Couldn\'t open the browser.',
  'Apoyar Meizi Hanzi':
      'Support Meizi Hanzi',
  'Meizi Hanzi es gratis, sin anuncios ni cuentas, y de código abierto. Así va a seguir.':
      'Meizi Hanzi is free, with no ads or accounts, and open source. It will stay that way.',
  'Si te está ayudando a aprender y quieres apoyar su desarrollo (más libros, grabaciones y ejercicios), puedes dejar un donativo voluntario. No desbloquea nada: la app es igual para todos.':
      'If it\'s helping you learn and you\'d like to support its development (more books, recordings and exercises), you can leave an optional donation. It doesn\'t unlock anything: the app is the same for everyone.',
  'Donar con PayPal':
      'Donate with PayPal',
  'Se abre en el navegador. Tú eliges la cantidad.':
      'Opens in your browser. You choose the amount.',
  'Otras formas de ayudar':
      'Other ways to help',
  'Recomiéndala a alguien que estudie chino, cuéntanos qué mejorar (Ajustes → Reportar un problema) o corrige una traducción en GitHub.':
      'Recommend it to someone learning Chinese, tell us what to improve (Settings → Report a problem) or fix a translation on GitHub.',
  'Ahora no':
      'Not now',
  // Beta 2: resumen de la beta, trazos reportados y aviso de versión nueva.
  'sí':
      'yes',
  'no':
      'no',
  'Resumen de la beta':
      'Beta summary',
  'Idioma: {0}':
      'Language: {0}',
  'Tutorial: {0}':
      'Tutorial: {0}',
  'terminado, escribió 人':
      'finished, wrote 人',
  'terminado':
      'finished',
  'omitido':
      'skipped',
  'Escritura':
      'Writing',
  'Días con actividad: {0}':
      'Days with activity: {0}',
  'Repasos: {0} · caracteres distintos: {1}':
      'Reviews: {0} · different characters: {1}',
  'Tiempo escribiendo: {0} min':
      'Time writing: {0} min',
  'Práctica: {0}':
      'Practice: {0}',
  'Lectura: {0} capítulos · libros propios: {1}':
      'Reading: {0} chapters · own books: {1}',
  'Racha: {0} días (máxima {1}) · meta diaria: {2}':
      'Streak: {0} days (best {1}) · daily goal: {2}',
  'Recordatorio: {0} · carácter del día: {1} · logros: {2}':
      'Reminder: {0} · character of the day: {1} · achievements: {2}',
  'Trazos que la app marcó mal ({0})':
      'Strokes the app marked wrong ({0})',
  'al revés':
      'backwards',
  'novato':
      'beginner',
  'Errores de la app: {0}':
      'App errors: {0}',
  'Resumen de la beta · Meizi Hanzi':
      'Beta summary · Meizi Hanzi',
  'Resumen copiado. Pégalo en un mensaje a quien te invitó.':
      'Summary copied. Paste it in a message to whoever invited you.',
  'Enviar mi opinión':
      'Send my feedback',
  'Este resumen se arma en tu teléfono con lo que has hecho en la app. Nada se envía solo: léelo y, si estás de acuerdo, compártelo con quien te invitó.':
      'This summary is put together on your phone from what you have done in the app. Nothing is sent on its own: read it and, if you agree, share it with whoever invited you.',
  'Tu comentario (opcional)':
      'Your comment (optional)',
  '¿Qué te confundió? ¿Qué te gustó? ¿Qué le falta?':
      'What confused you? What did you like? What is missing?',
  'Copiar':
      'Copy',
  'Lo que se comparte':
      'What gets shared',
  'Versión nueva: {0}':
      'New version: {0}',
  'Ya tienes la versión más reciente.':
      'You already have the latest version.',
  'No se pudo revisar. ¿Tienes internet?':
      'Couldn\'t check. Are you online?',
  'No se pudo saber qué versión tienes.':
      'Couldn\'t tell which version you have.',
  'Descargar':
      'Download',
  'Versiones nuevas':
      'New versions',
  'Tienes la versión {0}.':
      'You have version {0}.',
  'Avisarme cuando haya una nueva':
      'Tell me when there is a new one',
  'Revisa GitHub una vez al día. Solo consulta el número de versión: no envía nada sobre ti.':
      'Checks GitHub once a day. It only looks up the version number: nothing about you is sent.',
  'Buscar ahora':
      'Check now',
  'Un resumen de cómo usas la app, para mejorarla':
      'A summary of how you use the app, to improve it',
  '¡Gracias! Lo anotamos para revisarlo. Va en tu resumen (Ajustes → Enviar mi opinión).':
      'Thanks! We noted it to review. It goes in your summary (Settings → Send my feedback).',
  '¿Ese trazo estaba bien? Avísanos':
      'Was that stroke right? Tell us',
  '¿Alguno estaba bien?':
      'Was one of them right?',
  '¿Te aviso cuando haya una versión nueva?':
      'Should I tell you when there is a new version?',
  'Una vez al día, la app puede revisar en GitHub si salió una versión nueva y avisarte aquí. Solo consulta el número de versión: no envía nada sobre ti ni sobre tu progreso. Puedes cambiarlo en Ajustes.':
      'Once a day, the app can check GitHub for a new version and tell you here. It only looks up the version number: nothing about you or your progress is sent. You can change this in Settings.',
  'No, gracias':
      'No, thanks',
  'Sí, avísame':
      'Yes, tell me',
  'Cuando termine de bajar, ábrelo e instálalo: se instala encima, sin perder tu progreso.':
      'When it finishes downloading, open it and install it: it installs over the current one, without losing your progress.',
  'No encontré un navegador para descargarla.':
      'I couldn\'t find a browser to download it.',
  'Novedades':
      'What\'s new',
  // Beta 3: voz del teléfono al leer
  // Beta 3: Chino desde cero
  '¿Qué es un hanzi?':
      'What is a hanzi?',
  'Por qué el chino no tiene alfabeto y cuántos caracteres hace falta saber.':
      'Why Chinese has no alphabet and how many characters you need to know.',
  'El chino no tiene alfabeto':
      'Chinese has no alphabet',
  'En español juntas letras para formar palabras. En chino cada signo es un hanzi (汉字, «carácter chino»): una sílaba que casi siempre tiene significado propio. Toca cada uno para oírlo.':
      'In English you put letters together to make words. In Chinese each sign is a hanzi (汉字, "Chinese character"): one syllable that almost always has its own meaning. Tap each one to hear it.',
  'persona':
      'person',
  'montaña':
      'mountain',
  'sol, día':
      'sun, day',
  'grande':
      'big',
  'Las palabras se arman con caracteres':
      'Words are built from characters',
  'Muchas palabras juntan dos caracteres, y a veces se adivina por qué. Toca el signo de interrogación.':
      'Many words join two characters, and sometimes you can guess why. Tap the question mark.',
  'fuego':
      'fire',
  'volcán':
      'volcano',
  'electricidad':
      'electricity',
  'cerebro':
      'brain',
  'computadora':
      'computer',
  '¿Cuántos hay que aprender?':
      'How many do you need to learn?',
  'Existen decenas de miles, pero no hace falta saberlos todos: unos pocos se repiten muchísimo.':
      'There are tens of thousands, but you don\'t need them all: a few show up all the time.',
  'Los mil más usados cubren cerca del 90 % de lo que lees en un texto común.':
      'The thousand most used cover about 90% of what you read in an everyday text.',
  'Los del examen oficial HSK, del nivel 1 al 9. La app te los enseña de los más fáciles a los más difíciles.':
      'The ones in the official HSK exam, levels 1 to 9. The app teaches them from easiest to hardest.',
  'Ahora tú':
      'Your turn',
  'Muchos caracteres sencillos empezaron como dibujos.':
      'Many simple characters started as drawings.',
  '¿Qué crees que significa 木?':
      'What do you think 木 means?',
  'Árbol':
      'Tree',
  'Agua':
      'Water',
  'Fuego':
      'Fire',
  '木 (mù) es un árbol: el tronco, las ramas arriba y las raíces abajo.':
      '木 (mù) is a tree: the trunk, the branches on top and the roots below.',
  'De dónde vienen':
      'Where they come from',
  'Dibujos, ideas juntas y partes que dan el sonido: así se forman los caracteres.':
      'Drawings, combined ideas and parts that give the sound: how characters are made.',
  'Dibujos que se volvieron letras':
      'Drawings that became writing',
  'Los caracteres más antiguos eran dibujos de lo que nombran. Con los siglos se hicieron más simples y rectos, pero todavía se reconocen.':
      'The oldest characters were drawings of what they name. Over the centuries they became simpler and straighter, but you can still recognize them.',
  'sol':
      'sun',
  'un círculo con un punto':
      'a circle with a dot',
  'luna':
      'moon',
  'una luna creciente':
      'a crescent moon',
  'tres picos':
      'three peaks',
  'boca':
      'mouth',
  'una boca abierta':
      'an open mouth',
  'alguien caminando':
      'someone walking',
  'árbol':
      'tree',
  'ramas y raíces':
      'branches and roots',
  'Dos ideas juntas, una idea nueva':
      'Two ideas together, a new idea',
  'Otros juntan dos caracteres para formar una idea. Toca el signo de interrogación.':
      'Others join two characters to make an idea. Tap the question mark.',
  'descansar':
      'to rest',
  'brillante':
      'bright',
  'mujer':
      'woman',
  'hijo':
      'child',
  'bueno':
      'good',
  'Una parte da el significado y otra el sonido':
      'One part gives the meaning, another the sound',
  'La mayoría de los caracteres (unos 3 de cada 4) se forman así: una parte dice de qué trata y otra cómo suena. 马 (mǎ) significa caballo, pero aquí solo presta su sonido.':
      'Most characters (about 3 out of 4) are made like this: one part tells what it is about and another how it sounds. 马 (mǎ) means horse, but here it only lends its sound.',
  'suena «ma»':
      'sounds "ma"',
  'mamá':
      'mom',
  '¿…? (pregunta)':
      '…? (question)',
  'Los radicales':
      'Radicals',
  'La parte que da el significado se llama radical, y es una gran pista: 氵 (tres gotas) es agua; 口, boca; 木, árbol. En la app puedes estudiar por radical.':
      'The part that gives the meaning is called a radical, and it is a great clue: 氵 (three drops) is water; 口, mouth; 木, tree. In the app you can study by radical.',
  'río':
      'river',
  'mar':
      'sea',
  'lavar':
      'to wash',
  'comer':
      'to eat',
  'beber':
      'to drink',
  'bosque':
      'forest',
  '¿Qué tienen en común 河, 海 y 洗?':
      'What do 河, 海 and 洗 have in common?',
  'El agua (氵)':
      'Water (氵)',
  'La boca (口)':
      'The mouth (口)',
  'Los árboles (木)':
      'Trees (木)',
  'Los tres llevan 氵, el radical del agua: río, mar y lavar.':
      'All three have 氵, the water radical: river, sea and wash.',
  'Los trazos':
      'Strokes',
  'Los trazos básicos, las reglas del orden y tus primeros caracteres en el lienzo.':
      'The basic strokes, the order rules and your first characters on the canvas.',
  'Todo carácter se escribe con trazos':
      'Every character is written with strokes',
  'Un trazo es lo que dibujas sin levantar el dedo. Hay pocos tipos; estos son los más comunes:':
      'A stroke is what you draw without lifting your finger. There are only a few kinds; these are the most common:',
  'Horizontal':
      'Horizontal',
  'De izquierda a derecha →':
      'Left to right →',
  'Vertical':
      'Vertical',
  'De arriba hacia abajo ↓ (el segundo trazo)':
      'Top to bottom ↓ (the second stroke)',
  'Diagonales':
      'Diagonals',
  'Una baja a la izquierda ↙ y otra a la derecha ↘':
      'One falls to the left ↙ and the other to the right ↘',
  'Punto':
      'Dot',
  'Corto, hacia abajo y a la derecha (el de arriba)':
      'Short, down and to the right (the one on top)',
  'Quiebre':
      'Turn',
  'Cambia de dirección sin levantar el dedo (arriba y a la derecha)':
      'Changes direction without lifting your finger (top and right side)',
  'Gancho':
      'Hook',
  'Termina con un pequeño gancho (el del centro)':
      'Ends with a small hook (the middle one)',
  'El orden sí importa':
      'Order matters',
  'Los trazos tienen un orden fijo: así la escritura sale más rápida y bonita, y la app sabe qué trazo esperas. Las reglas principales:':
      'Strokes have a fixed order: it makes writing faster and nicer, and the app knows which stroke to expect. The main rules:',
  'Arriba antes que abajo':
      'Top before bottom',
  'Los tres horizontales, de arriba hacia abajo':
      'The three horizontals, from top to bottom',
  'Izquierda antes que derecha':
      'Left before right',
  'Los tres trazos, de izquierda a derecha':
      'The three strokes, from left to right',
  'Horizontal antes que vertical':
      'Horizontal before vertical',
  'Cuando se cruzan':
      'When they cross',
  'De afuera hacia adentro':
      'Outside before inside',
  'El marco primero; la base que lo cierra, al final':
      'The frame first; the bottom that closes it, last',
  'El centro antes que los lados':
      'Center before the sides',
  'Cuando el centro destaca':
      'When the center stands out',
  'Míralo':
      'Watch it',
  'Así se escribe 十: primero el horizontal, luego el vertical. Toca para repetirlo.':
      'This is how 十 is written: first the horizontal, then the vertical. Tap to replay.',
  'Escribe 十':
      'Write 十',
  'Con el dedo: el horizontal de izquierda a derecha y luego el vertical de arriba hacia abajo.':
      'With your finger: the horizontal from left to right, then the vertical from top to bottom.',
  'Escribe 口':
      'Write 口',
  'Tres trazos: el lado izquierdo; arriba y a la derecha en uno solo (el quiebre); y la base, que cierra.':
      'Three strokes: the left side; the top and right side in one go (the turn); and the bottom, which closes it.',
  'El pinyin':
      'Pinyin',
  'Cómo se escribe la pronunciación con nuestras letras, y los sonidos que engañan.':
      'How pronunciation is written with our letters, and the sounds that trick you.',
  'El chino escrito con nuestras letras':
      'Chinese written with our letters',
  'Los caracteres no dicen cómo suenan. Para eso existe el pinyin: la pronunciación escrita con letras latinas. No reemplaza a los caracteres; es una ayuda para leer y para escribir en el teléfono.':
      'Characters don\'t tell you how they sound. That\'s what pinyin is for: pronunciation written with Latin letters. It doesn\'t replace characters; it helps you read and type on your phone.',
  'hola':
      'hello',
  'Muchos sonidos ya los conoces':
      'You already know many sounds',
  'm, f, n, l, s, w, y y las vocales a, i, o, u suenan casi como en español. Toca para oír:':
      'm, f, n, l, s, w, y and the vowels a, i, o, u sound much like in Spanish ("a" as in father, "i" as in machine). Tap to hear:',
  'Como en «mamá».':
      'As in "mama".',
  'Como en «niño».':
      'As in "knee".',
  'Como en «luna».':
      'Like "loo".',
  'Como «uo»: la w es una u rápida.':
      'Like "woh": the w is a quick u.',
  'Los que engañan (1)':
      'Tricky ones (1)',
  'Se escriben con letras conocidas, pero suenan distinto:':
      'They use familiar letters, but sound different:',
  'Como la «j» de «jamón», pero suave.':
      'Like English "h", a little throatier.',
  'Una «s» con la lengua abajo, sonriendo: casi «si».':
      'Between "s" and "sh", with your tongue down and a smile: almost "see".',
  'Una «ch» con un soplo de aire.':
      'Like "ch" in "cheese", with a puff of air.',
  'Una «ch» suave, sin soplo.':
      'Like "j" in "jeep", soft, with no puff of air.',
  'Como «ds», sin soplo.':
      'Like "ds" in "kids".',
  'Como «ts», con un soplo de aire.':
      'Like "ts" in "cats", with a puff of air.',
  'Los que engañan (2)':
      'Tricky ones (2)',
  'Y estos, que no existen en español:':
      'And these, which don\'t exist in Spanish:',
  'Una «ch» con la punta de la lengua hacia atrás.':
      'Like "j" in "jump", with the tip of the tongue curled back.',
  'Igual que zh, pero con un soplo de aire.':
      'Same as zh, but with a puff of air.',
  'Como la «sh» del inglés, con la lengua hacia atrás.':
      'Like "sh", with the tongue curled back.',
  'Como la «r» del inglés: nunca vibra.':
      'Like the "r" in "run" (never rolled).',
  'Di «i» con los labios redondos, como para decir «u».':
      'Say "ee" with your lips rounded as for "oo".',
  'Una «e» con la boca relajada, sin sonreír.':
      'Like the "u" in "duh", with a relaxed mouth.',
  '¿Cuál oíste?':
      'Which one did you hear?',
  'Escucha y elige. Puedes repetirlo las veces que quieras.':
      'Listen and choose. You can replay it as many times as you like.',
  'Los tonos':
      'Tones',
  'La melodía de cada sílaba: cuatro tonos (y uno ligero) que cambian el significado.':
      'The melody of each syllable: four tones (and a light one) that change the meaning.',
  'El tono cambia el significado':
      'The tone changes the meaning',
  'En chino cada sílaba tiene una melodía, el tono. La misma sílaba con otro tono es otra palabra. Escucha:':
      'In Chinese every syllable has a melody, its tone. The same syllable with another tone is another word. Listen:',
  'cáñamo':
      'hemp',
  'caballo':
      'horse',
  'regañar':
      'to scold',
  'Cuatro tonos (y uno ligero)':
      'Four tones (and a light one)',
  'La marca sobre la vocal dibuja la melodía. Toca cada uno:':
      'The mark over the vowel draws the melody. Tap each one:',
  '¿Qué tono oíste?':
      'Which tone did you hear?',
  'Un truco para después':
      'A tip for later',
  'Cuando van dos terceros tonos seguidos, el primero se dice como segundo: 你好 se escribe nǐ hǎo, pero suena «ní hǎo». No hace falta memorizarlo: escucha e imita.':
      'When two third tones come together, the first one is said as a second tone: 你好 is written nǐ hǎo but sounds "ní hǎo". No need to memorize it: listen and imitate.',
  'Tus primeras palabras':
      'Your first words',
  'Saludar, agradecer y escribir tres caracteres que vas a ver todo el tiempo.':
      'Greeting, thanking and writing three characters you\'ll see all the time.',
  'Saludar y agradecer':
      'Greeting and thanking',
  'Toca cada palabra para oírla.':
      'Tap each word to hear it.',
  'gracias':
      'thank you',
  'adiós':
      'goodbye',
  'yo':
      'I, me',
  'tú':
      'you',
  'Escribe 大':
      'Write 大',
  '«Grande»: una persona con los brazos abiertos. Tres trazos: el horizontal y luego las dos diagonales.':
      '"Big": a person with open arms. Three strokes: the horizontal, then the two diagonals.',
  'Escribe 小':
      'Write 小',
  '«Pequeño»: primero el gancho del centro, luego el lado izquierdo y el derecho.':
      '"Small": first the hook in the middle, then the left side and the right side.',
  'Escribe 不':
      'Write 不',
  '«No»: el horizontal de arriba, la diagonal a la izquierda, el vertical y el punto.':
      '"No": the top horizontal, the left diagonal, the vertical and the dot.',
  '¡Ya tienes las bases!':
      'You have the basics!',
  'Chino desde cero':
      'Chinese from zero',
  'Paso {0} de {1}':
      'Step {0} of {1}',
  'Atrás':
      'Back',
  'toca':
      'tap',
  '¡Exacto!':
      'Exactly!',
  'Casi.':
      'Not quite.',
  'Escuchar':
      'Listen',
  'Otra':
      'Another',
  'Toca «Escuchar» y elige.':
      'Tap "Listen" and choose.',
  'Alto y parejo, como sosteniendo una nota.':
      'High and level, like holding a note.',
  'Sube, como cuando preguntas «¿sí?».':
      'Rises, like asking "yes?".',
  'Baja hasta el fondo; a veces sube un poco al final.':
      'Dips low; sometimes it rises a little at the end.',
  'Baja de golpe, como una orden: «¡no!».':
      'Falls sharply, like a command: "no!".',
  'Tono neutro: sin marca, corto y suave, como el ma de 吗 (al final de una pregunta).':
      'Neutral tone: no mark, short and light, like the ma in 吗 (at the end of a question).',
  'Otra vez':
      'Again',
  'Sigue la silueta. Si te equivocas, te muestra el trazo.':
      'Follow the outline. If you make a mistake, it shows you the stroke.',
  // Chino desde cero: la pregunta de la primera vez y los candados
  'Desde cero: {0} · lecciones: {1} de {2}':
      'From scratch: {0} · lessons: {1} of {2}',
  'lo eligió':
      'chosen',
  '¿Nunca has estudiado chino?':
      'Never studied Chinese before?',
  'Empieza desde cero: {0} lecciones cortas (unos {1} minutos en total) te explican lo básico antes de escribir.':
      'Start from scratch: {0} short lessons (about {1} minutes in all) explain the basics before you write.',
  'Empezar desde cero':
      'Start from scratch',
  '¡Terminaste «Chino desde cero»!':
      'You finished "Chinese from zero"!',
  'Después':
      'Later',
  // Inicio en lista (cristal)
  '1 nuevo':
      '1 new',
  '{0} nuevos':
      '{0} new',
  'Todo al día por hoy':
      'All caught up for today',
  'Hoy llevas {0} de {1}. Racha de {2} días.':
      'Today: {0} of {1}. {2}-day streak.',
  'Frases esenciales':
      'Essential phrases',
  'frases esenciales':
      'essential phrases',
  'Saludos':
      'Greetings',
  'Cortesía':
      'Courtesy',
  'Presentarse':
      'Introducing yourself',
  'Para comunicarte':
      'Getting by',
  'Compras':
      'Shopping',
  'Comida':
      'Food',
  'Direcciones y transporte':
      'Directions and transportation',
  'Emergencias':
      'Emergencies',
  'Todas':
      'All',
  'Practicada':
      'Practiced',
  'Lo que hay que saber decir':
      'What you need to be able to say',
  'Escuchar y elegir':
      'Listen and choose',
  'Armar la frase':
      'Build the phrase',
  'Oye la frase y elige qué significa.':
      'Hear the phrase and choose what it means.',
  'Ordena las palabras para decirla en chino.':
      'Put the words in order to say it in Chinese.',
  '{0} de {1} practicadas':
      '{0} of {1} practiced',
  'No hay frases para practicar':
      'There are no phrases to practice',
  '¿Cómo se dice en chino?':
      'How do you say it in Chinese?',
  'Toca las palabras en orden':
      'Tap the words in order',
  '¡Así se dice!':
      'That\'s how you say it!',
  'Se dice así:':
      'Here\'s how you say it:',
  // Bandera «Reportar un error» en cada ejercicio
  'Chino desde cero · lección {0} «{1}» · paso {2}: {3}':
      'Chinese from zero · lesson {0} "{1}" · step {2}: {3}',
  'Frase esencial: {0} ({1})':
      'Essential phrase: {0} ({1})',
  'Vocabulario · {0}':
      'Vocabulary · {0}',
  'Vocabulario · palabra {0} ({1}) · {2}':
      'Vocabulary · word {0} ({1}) · {2}',
  'Escucha · {0}':
      'Listening · {0}',
  'Escucha · palabra {0} ({1}) · {2}':
      'Listening · word {0} ({1}) · {2}',
  'Tonos · {0}':
      'Tones · {0}',
  'Tonos · sílaba {0} ({1}, {2})':
      'Tones · syllable {0} ({1}, {2})',
  'Tonos · palabra {0} ({1})':
      'Tones · word {0} ({1})',
  'Pinyin · {0}':
      'Pinyin · {0}',
  'Pinyin · palabra {0} ({1}) · {2}':
      'Pinyin · word {0} ({1}) · {2}',
  '{0} · pregunta {1}: {2} ({3})':
      '{0} · question {1}: {2} ({3})',
  // Fase 1, «Calma»: una línea por renglón
  'Racha: 1 día':
      'Streak: 1 day',
  'Racha: {0} días':
      'Streak: {0} days',
  'Ajustes: hay una versión nueva':
      'Settings: a new version is available',
  'Lo básico para hablar':
      'The basics for speaking',
  'Oye una sílaba y elige su tono':
      'Hear a syllable, pick its tone',
  'Oye una palabra y elige cuál es':
      'Hear a word, pick which one it is',
  'Las palabras del nivel':
      'The words of this level',
  'Escribe cómo se lee':
      'Type how it\'s read',
  'Mejor: {0}':
      'Best: {0}',
  'Para saber por dónde empezar':
      'Find out where to start',
  'Mantén presionado un botón de sonido para oírlo más lento.':
      'Press and hold any sound button to hear it slower.',
  'Los 214 y sus familias':
      'All 214 and their families',
  'Más':
      'More',
  'Míralo dibujarse':
      'Watch it being drawn',
  'Oraciones con este carácter':
      'Sentences with this character',
  'Los caracteres de su familia':
      'The characters in its family',
  'Aprobado':
      'Passed',
  'Comentario: {0}':
      'Comment: {0}',
  // Meta diaria (HabitoRepositorio.opcionesMeta)
  'Suave':
      'Gentle',
  'Normal':
      'Normal',
  'Seria':
      'Serious',
  'Intensa':
      'Intense',
  'Al practicar por nivel, la sesión te ofrece parar al llegar a este número. También es el tope de «Continuar».':
      'When you practice by level, the session offers to stop at this number. It also caps "Continue".',
  'Aprender algo más':
      'Learn something more',
  'Avance de la ronda':
      'Round progress',
  'Con silueta: {0}':
      'With outline: {0}',
  'Continuar':
      'Continue',
  'De memoria: {0}':
      'From memory: {0}',
  'Desde hoy, lo nuevo de «Continuar» y la práctica salen de este nivel. Se cambia en Ajustes.':
      'From today, new items in "Continue" and practice come from this level. You can change it in Settings.',
  'Escribir':
      'Write',
  'Escribir por nivel':
      'Write by level',
  'Escríbelo de memoria':
      'Write it from memory',
  'Frase':
      'Phrase',
  'Hoy':
      'Today',
  'La app revisa cada trazo: la forma, el orden y la dirección. Las primeras veces ves la silueta; en cuanto te sale, escribes de memoria.':
      'The app checks every stroke: shape, order and direction. At first you see the outline; once you get it right, you write from memory.',
  'Listo por hoy':
      'Done for today',
  'Lo nuevo es de este nivel (al terminarlo, sigue el otro):':
      'New items come from this level (then from the next one):',
  'Lo que viste hoy vuelve cuando estés por olvidarlo.':
      'What you saw today comes back when you are about to forget it.',
  'Los 3,000 del HSK, y buscar':
      '3,000 characters, and search',
  'Meta diaria: cuántas tarjetas quieres hacer al día. También marca cuánto te da de nuevo «Continuar».':
      'Daily goal: how many cards you want to do a day. It also sets how much new material "Continue" gives you.',
  'No lo recuerdo: ver la silueta':
      'I don\'t remember: show the outline',
  'Nuevo':
      'New',
  'Nuevo: escríbelo sobre la silueta':
      'New: write it over the outline',
  'Palabra':
      'Word',
  'Repaso':
      'Review',
  'Ronda terminada':
      'Round finished',
  'Seguir':
      'Keep going',
  'en {0} años':
      'in {0} years',
  'unos {0} min':
      'about {0} min',
  'Sin errores: {0} · con silueta: {1}':
      'No mistakes: {0} · with outline: {1}',
  'con silueta':
      'with outline',
  'de memoria':
      'from memory',
  'Calendario de repasos':
      'Review schedule',
  'FSRS-6, de Open Spaced Repetition (github.com/open-spaced-repetition): fórmulas y parámetros publicados, escritos de nuevo para la app.':
      'FSRS-6, by Open Spaced Repetition (github.com/open-spaced-repetition): published formulas and parameters, rewritten for the app.',
  'Ahora empiezan las unidades: cada día, «Continuar» te repasa lo que estás por olvidar y te lleva al paso que sigue. En Repasar entrenas los tonos y en Leer hay cuentos cortos con audio.':
      'Now the units begin: each day, "Continue" reviews what you\'re about to forget and takes you to the next step. In Review you train tones, and in Read there are short stories with audio.',
  'Al terminar podrás:':
      'When you finish, you\'ll be able to:',
  'Algunos caracteres, a mano':
      'A few characters, by hand',
  'Armar':
      'Build',
  'Camino':
      'Path',
  'Camino · HSK {0}, unidad {1} «{2}» · {3}: {4}':
      'Path · HSK {0}, unit {1} "{2}" · {3}: {4}',
  'Chino desde cero, lección {0}':
      'Chinese from scratch, lesson {0}',
  'Con {0} se abre la flor. Esto es lo que falló:':
      '{0} opens the flower. This is what went wrong:',
  'Decir':
      'Say',
  'Di cada línea en voz alta':
      'Say each line out loud',
  'Diez preguntas para abrir la flor':
      'Ten questions to open the flower',
  'El diálogo en voz alta':
      'The dialogue, out loud',
  'Es cierto':
      'True',
  'Gramática':
      'Grammar',
  'Gramática y oraciones':
      'Grammar and sentences',
  'HSK {0} · unidad {1}':
      'HSK {0} · unit {1}',
  'Hablas tú por {0} ({1})':
      'You speak for {0} ({1})',
  'Hecho':
      'Done',
  'Palabras nuevas, poco a poco':
      'New words, a few at a time',
  'Lo que sigue es la primera unidad: saludar. Las lecciones quedan al principio de la rama, por si quieres repasarlas.':
      'Next is the first unit: greetings. The lessons stay at the start of the branch, in case you want to review them.',
  'Lo que ya viste vuelve cuando estés por olvidarlo':
      'What you\'ve seen comes back when you\'re about to forget it',
  'No es cierto':
      'False',
  'Oír':
      'Listen',
  'Prueba':
      'Test',
  'Quedan unos {0} min. Puedes seguir o volver más tarde.':
      'About {0} min left. Keep going, or come back later.',
  'Repasar':
      'Review',
  'Repasar sus palabras':
      'Review its words',
  'Repetir la prueba':
      'Retake the test',
  'Repásala':
      'Review it',
  'Se abrió la flor':
      'The flower opened',
  'Se le cayó un pétalo: las estás olvidando':
      'It dropped a petal: you\'re forgetting them',
  'Sigue la unidad {0}: {1}.':
      'Next is unit {0}: {1}.',
  'Sigue «{0}». Puedes parar aquí: no se pierde nada.':
      'Next: "{0}". You can stop here; nothing is lost.',
  'Simulacro HSK {0}':
      'HSK {0} mock test',
  'Sin repasos por hoy':
      'No reviews today',
  'Sí, seguir':
      'Yes, go on',
  'Te toca: dila en voz alta':
      'Your turn: say it out loud',
  'Terminada':
      'Finished',
  'Terminada, conviene repasarla':
      'Finished; worth reviewing',
  'Tu mejor: {0}':
      'Your best: {0}',
  'Un diálogo corto y de qué hablan':
      'A short dialogue and what they talk about',
  'Unidad {0}':
      'Unit {0}',
  'Unidad {0} · {1}':
      'Unit {0} · {1}',
  'Unidad {0}: {1}':
      'Unit {0}: {1}',
  'Ya la dije: comparar':
      'I said it: compare',
  'Ya puedes: {0}.':
      'Now you can: {0}.',
  'Yo':
      'Me',
  'camino':
      'path',
  'el diálogo':
      'the dialogue',
  '{0} de {1} pasos':
      '{0} of {1} steps',
  '{0} preguntas en {1} minutos':
      '{0} questions in {1} minutes',
  '{0} y luego la unidad {1}':
      '{0}, then unit {1}',
  '{0}: hay una versión nueva':
      '{0}: there\'s a new version',
  '{0}: listo':
      '{0}: done',
  '¿Es lo que escuchas?':
      'Is this what you hear?',
  '¿Qué palabra falta?':
      'Which word is missing?',
  '¿Sonó parecido?':
      'Did it sound similar?',
  '¿Ya lo sabes? Haz la prueba y salta la unidad':
      'Already know it? Take the test and skip the unit',
  '¿Ya sabes algo de chino? Omítelas. En Repasar, el examen de ubicación decide en qué unidad empiezas.':
      'Already know some Chinese? Skip them. In Review, the placement test decides which unit you start with.',
  'Tu teléfono tiene activado el ahorro de batería: la app no pide 120 Hz y la rama no se mueve.':
      'Your phone\'s battery saver is on: the app doesn\'t ask for 120 Hz and the branch stays still.',
  'Al principio cuesta: es lo más difícil para quien habla español, y mejora rápido con práctica. En Repasar → Tonos hay un entrenador completo.':
      'It\'s hard at first (it\'s the trickiest part for most learners) and it improves quickly with practice. Review → Tones has a full trainer.',
  'Unidades cortas para entender, hablar, leer y escribir. Una flor por cada una.':
      'Short units to understand, speak, read and write. One flower for each.',
  'El camino (examen nuevo)':
      'The path (new exam)',
  'Qué palabras y qué gramática lleva cada nivel del examen nuevo: tablas de github.com/ofou/hsk, © 2021 Shawky. Los diálogos, los ejemplos y las explicaciones están escritos para la app, con ayuda de IA.':
      'Which words and grammar belong to each level of the new exam: tables from github.com/ofou/hsk, © 2021 Shawky. The dialogues, examples and explanations were written for the app, with the help of AI.',
  '• 120 Hz solo cuando hace falta (modo automático).\n• La rama solo se anima al abrirse una flor: a 30 cuadros por segundo, 30 segundos, y se apaga sola.\n• Nada se anima ni corre con otra pantalla encima o con la app en segundo plano.\n• Al escribir, la cuadrícula y la silueta se dibujan una sola vez.\n• El sonido suelta el reproductor al terminar.':
      '• 120 Hz only when needed (automatic mode).\n• The branch only animates when a flower opens: at 30 frames per second, for 30 seconds, then it stops on its own.\n• Nothing animates or runs while another screen is on top or the app is in the background.\n• When writing, the grid and the outline are drawn only once.\n• Sound releases the player when it finishes.',
  '-n: termina con la punta de la lengua detrás de los dientes. -ng: termina con la lengua atrás, como en «tango» justo antes de la g.':
      '-n: finish with the tip of your tongue behind your teeth, as in "sin". -ng: finish with the back of your tongue raised, as in "sing".',
  'Abrir los ajustes del teléfono':
      'Open phone settings',
  'Alto y parejo, como si sostuvieras una nota.':
      'High and level, as if holding a note.',
  'Bájala hasta el fondo y quédate abajo; al final sube un poco.':
      'Drop it to the bottom and stay low; rise a little at the end.',
  'Cada ronda entrena la voz':
      'Every round trains your voice',
  'Corta y sin fuerza.':
      'Short and light.',
  'Curva del tono nativo':
      'Native tone curve',
  'Di las dos y compárate':
      'Say both and compare',
  'Dilo otra vez':
      'Say it again',
  'Dilo y mira cómo te salió':
      'Say it and see how it went',
  'Dos sílabas':
      'Two syllables',
  'Déjala caer de golpe, como al decir «¡ya!».':
      'Let it fall sharply, like a firm "No!"',
  'Grabar tu voz':
      'Record your voice',
  'Igual que zh y j, pero con un soplo de aire. ch: la lengua hacia atrás. q: la lengua plana y los labios como en una sonrisa.':
      'Like zh and j, but with a puff of air. ch: tongue curled back. q: tongue flat, lips as in a smile.',
  'La diferencia es el aire. Pon la mano frente a la boca: con p, t y k se siente un soplo; con b, d y g, no.':
      'The difference is the air. Hold your hand in front of your mouth: p, t and k give a puff; b, d and g don\'t.',
  'La tuya':
      'Yours',
  'Nativa':
      'Native',
  'No distinguí tu voz del ruido. Prueba en un lugar más callado.':
      'I couldn\'t tell your voice from the noise. Try somewhere quieter.',
  'No se pudo usar el micrófono. Puede que otra app lo esté usando.':
      'Couldn\'t use the microphone. Another app may be using it.',
  'No te oí. Acerca el teléfono y dilo con más fuerza.':
      'I didn\'t hear you. Bring the phone closer and speak up.',
  'Oye, mira cómo se mueve la voz y repite.':
      'Listen, watch how the voice moves, and repeat.',
  'Para grabarte hace falta el permiso del micrófono. Tu voz no sale del teléfono: se compara aquí y se borra.':
      'Recording needs the microphone permission. Your voice never leaves the phone: it\'s compared here and then erased.',
  'Saltar':
      'Skip',
  'Sonidos parecidos':
      'Similar sounds',
  'Sonidos parecidos · {0}':
      'Similar sounds · {0}',
  'Sonidos parecidos · {0} ({1})':
      'Similar sounds · {0} ({1})',
  'Sube, como cuando preguntas «¿qué?».':
      'Goes up, like when you ask "What?"',
  'Te escucho…':
      'Listening…',
  'Terminar de grabar':
      'Stop recording',
  'Toca y dilo':
      'Tap and say it',
  'Tu curva de tono sobre la nativa':
      'Your tone curve over the native one',
  'Tu tono':
      'Your tone',
  'Tu tono · {0}':
      'Your tone · {0}',
  'Tu tono · {0} ({1})':
      'Your tone · {0} ({1})',
  'Una sílaba':
      'One syllable',
  'r: la lengua hacia atrás, sin vibrar ni tocar el paladar. l: como en español.':
      'r: tongue curled back, close to the roof of your mouth without touching it. l: as in English "let".',
  'sh: la lengua hacia atrás, como al pedir silencio. x: la lengua plana, tocando los dientes de abajo, y los labios como en una sonrisa.':
      'sh: tongue curled back, close to English "sh". x: tongue flat, touching your lower teeth, lips as in a smile.',
  'tono neutro':
      'the neutral tone',
  'z: como «ts», sin soplo. c: como «ts», con un soplo de aire.':
      'z: like the "ds" in "kids", no puff. c: like the "ts" in "cats", with a puff of air.',
  'zh y j, sh y x, b y p…':
      'zh and j, sh and x, b and p…',
  'zh: la punta de la lengua hacia atrás, sin tocar los dientes. j: la lengua plana, tocando los dientes de abajo, y los labios como en una sonrisa.':
      'zh: tip of the tongue curled back, away from your teeth. j: tongue flat, touching your lower teeth, lips as in a smile.',
  '{0} y {1}':
      '{0} and {1}',
  '{0}: no se distingue bien; es {1}':
      '{0}: hard to tell; it\'s {1}',
  '{0}: sonó a {1}; es {2}':
      '{0}: sounded like {1}; it\'s {2}',
  '¡Ese es!':
      'That\'s it!',
  '¡Qué bien suenas!':
      'You sound great!',
  'ü: di «i» y, sin mover la lengua, junta los labios como para decir «u».':
      'ü: say "ee" and, without moving your tongue, round your lips as if to say "oo".',
  'A mano y con el teclado':
      'By hand and with the keyboard',
  'Cinco oraciones en voz alta. No cuenta':
      'Five sentences out loud. Not scored',
  'Después, escribe el pinyin sin tonos y toca los caracteres que quieras. Los nombres pueden cambiar según tu teléfono.':
      'Then type the pinyin without tones and tap the characters you want. The names may differ on your phone.',
  'En Ajustes, busca «Teclados», toca «Añadir nuevo teclado» y elige «Chino simplificado» con «Pinyin».':
      'In Settings, search for "Keyboards", tap "Add New Keyboard" and choose "Chinese, Simplified" with "Pinyin".',
  'En los ajustes de idioma y teclado del sistema, agrega «Chino simplificado» con «Pinyin».':
      'In your system\'s language and keyboard settings, add "Chinese (Simplified)" with "Pinyin".',
  'En los ajustes del teclado (en Gboard, el engrane), abre «Idiomas», agrega «Chino (simplificado)» y elige «Pinyin».':
      'In your keyboard\'s settings (in Gboard, the gear), open "Languages", add "Chinese (Simplified)" and choose "Pinyin".',
  'Entendido':
      'Got it',
  'Escribe a mano el carácter que falta':
      'Write the missing character by hand',
  'Escribir con teclado':
      'Type on the keyboard',
  'Escribiste:':
      'You typed:',
  'Escríbela en chino':
      'Type it in Chinese',
  'Eso está en letras: cambia a tu teclado chino.':
      'Those are letters: switch to your Chinese keyboard.',
  'Faltaba: {0}':
      'Missing: {0}',
  'Léelo sin ayuda. Si una oración no se entiende, tócala.':
      'Read it without help. If a sentence isn\'t clear, tap it.',
  'Otras cinco':
      'Another five',
  'Oye una oración y escríbela':
      'Hear a sentence and type it',
  'Parte oral':
      'Speaking part',
  'Pon las palabras en orden':
      'Put the words in order',
  'Poner el teclado chino':
      'Add the Chinese keyboard',
  'Por ahora, con fichas':
      'Use word tiles for now',
  'Se escribe así:':
      'It\'s written like this:',
  'Sigue HSK {0}, unidad {1}: {2}.':
      'Next is HSK {0}, unit {1}: {2}.',
  'Un texto corto y sus preguntas':
      'A short text and its questions',
  'Ya lo leí':
      'I\'ve read it',
  '¡Así se escribe!':
      'That\'s how it\'s written!',
  '¿No tienes teclado chino?':
      'No Chinese keyboard?',
  'Primero óyelo, las veces que quieras. El texto viene después.':
      'Listen first, as many times as you like. The text comes next.',
  'Oración {0} de {1}':
      'Sentence {0} of {1}',
  '{0} oraciones':
      '{0} sentences',
  'Ya lo oí':
      'I\'ve heard it',
  'Comparar con un modelo':
      'Compare with a model',
  'Escribe aquí, en chino':
      'Write here, in Chinese',
  'Llevas {0} de unos {1} caracteres':
      '{0} of about {1} characters',
  'Ya lo escribí en papel':
      'I wrote it on paper',
  'El tuyo':
      'Yours',
  'Ten tu hoja a la mano.':
      'Keep your sheet of paper handy.',
  'Volver a escribir':
      'Back to writing',
  'Un modelo: {0}':
      'A model: {0}',
  'Fíjate en el tuyo':
      'Check yours',
  '¿Cuenta lo que se pide?':
      'Does it cover what was asked?',
  '¿Las oraciones se unen, como en el modelo?':
      'Do the sentences link up, as in the model?',
  '¿Cada una termina con su signo?':
      'Does each one end with its punctuation mark?',
  'La app no califica párrafos. Si puedes, enséñaselo a alguien que hable chino.':
      'The app doesn\'t grade paragraphs. If you can, show yours to someone who speaks Chinese.',
  '{0}, ya la usaste':
      '{0}, already used',
  'Un párrafo':
      'A paragraph',
  'Otro tema':
      'Another topic',
  'Lo escribes y lo comparas. No cuenta':
      'You write it and compare it. It doesn\'t count',
  'Copiado':
      'Copied',
  'Oír, leer y escribir un texto':
      'Hear, read and write a text',
  'Ir a otro nivel':
      'Go to another level',
  'Textos por temas':
      'Texts by topic',
  '{0} temas con textos cortos de hoy. Elige los que te interesan.':
      '{0} topics with short, present-day texts. Pick the ones that interest you.',
  'A este nivel cada quien necesita un chino distinto. Empieza por lo que te interesa: no hay orden.':
      'At this level everyone needs a different kind of Chinese. Start with what interests you: there is no order.',
  'HSK 7-9, por temas':
      'HSK 7-9, by topic',
  '{0} de {1} textos':
      '{0} of {1} texts',
  'La vida de las personas':
      'People and daily life',
  'El país y la sociedad':
      'Country and society',
  'Cultura y tradiciones':
      'Culture and traditions',
  'Naturaleza y medio ambiente':
      'Nature and the environment',
  'Ciencia y tecnología':
      'Science and technology',
  'Por temas':
      'By topic',
  'Terminado':
      'Finished',
  'Seguir: texto {0}':
      'Continue: text {0}',
  'Cada texto trae sus palabras de HSK 7-9, su traducción y tres preguntas. Se pueden leer en cualquier orden.':
      'Each text comes with its HSK 7-9 words, a translation and three questions. You can read them in any order.',
  'Textos escritos para Meizi Hanzi con ayuda de IA. Falta que los revise un hablante nativo.':
      'Texts written for Meizi Hanzi with the help of AI. A native speaker has yet to review them.',
  'Textos por temas (HSK 7-9)':
      'Texts by topic (HSK 7-9)',
  'Escritos para Meizi Hanzi con ayuda de IA, un tema por cada uno de los 29 del temario oficial. Falta que los revise un hablante nativo.':
      'Written for Meizi Hanzi with the help of AI, one topic for each of the 29 in the official syllabus. A native speaker has yet to review them.',
  'Obra propia':
      'Original work',
  'Texto {0} de {1}':
      'Text {0} of {1}',
  'Texto {0} leído':
      'Text {0} read',
  'Texto leído':
      'Text read',
  'Terminé este texto':
      'I finished this text',
  'Practicar 1 palabra':
      'Practice 1 word',
  'Practicar {0} palabras':
      'Practice {0} words',
  'Escuchar el texto':
      'Listen to the text',
  'Palabras de este texto: {0}':
      'Words in this text: {0}',
  'Practica con alguien':
      'Practice with someone',
  'Guiones para hablar entre dos':
      'Scripts for two people',
  'Ninguna app, tampoco esta, te da soltura para platicar: eso se logra hablando con personas. Busca a un compañero, un maestro o alguien que quiera intercambiar idiomas.':
      'No app, this one included, will make you fluent in conversation: that comes from talking with people. Find a classmate, a teacher or someone who wants a language exchange.',
  'Cada quien elige un papel y lee solo el suyo: el otro sabe cosas que tú no.':
      'Each person picks a role and reads only their own: the other one knows things you don\'t.',
  'Hablen sin leer. Las frases son por si te atoras, no un diálogo para recitar.':
      'Talk without reading. The phrases are there in case you get stuck, not a dialogue to recite.',
  'Al terminar, cambien de papel y háganlo otra vez.':
      'When you finish, swap roles and do it again.',
  'Elige tu papel':
      'Choose your role',
  'Tu papel':
      'Your role',
  'Lo que tienes que hacer':
      'What you need to do',
  'Por si te atoras':
      'In case you get stuck',
  'Ya lo practicamos':
      'We practiced it',
  'Guion: {0} ({1})':
      'Script: {0} ({1})',
  'Falta un permiso':
      'One permission needed',
  'Android necesita tu permiso para que Meizi Hanzi instale sus versiones nuevas. En la pantalla que sigue, actívalo y regresa. Solo se hace una vez.\n\nSi la app se cierra, ábrela y vuelve a Ajustes: lo que ya bajó sigue aquí.':
      'Android needs your permission for Meizi Hanzi to install its new versions. On the next screen, turn it on and come back. You only do this once.\n\nIf the app closes, open it and go back to Settings: what was downloaded is still here.',
  'Son {0} MB. Se instala encima, sin perder tu progreso.':
      '{0} MB. It installs over the current one, without losing your progress.',
  'Bajando: {0} de {1} MB':
      'Downloading: {0} of {1} MB',
  'Comprobando que sea el archivo oficial…':
      'Checking that it is the official file…',
  'Ya bajó. Android te pedirá confirmar la instalación.':
      'Downloaded. Android will ask you to confirm the installation.',
  'Se cortó la conexión. Si lo intentas otra vez, sigue desde donde se quedó.':
      'The connection dropped. If you try again, it continues where it left off.',
  'No hay espacio en el teléfono. Libera unos {0} MB e inténtalo otra vez.':
      'There is no space on the phone. Free up about {0} MB and try again.',
  'El archivo llegó dañado o no era el oficial, así que lo borré.':
      'The file was damaged or was not the official one, so I deleted it.',
  'Android no dejó instalarla desde aquí. Puedes bajarla con el navegador.':
      'Android did not allow installing it from here. You can download it with the browser.',
  'Con el navegador':
      'With the browser',
  'Actualizar':
      'Update',
  'Instalar':
      'Install',
  'Reintentar':
      'Try again',
  'No hay grabación de esto y no sonó ninguna voz en chino. Puedes elegir otra en Ajustes › Voz.':
      'There is no recording of this and no Chinese voice played. You can choose another one in Settings › Voice.',
  'Tu teléfono no dejó abrir esa pantalla.':
      'Your phone didn\'t allow opening that screen.',
  'La que esté elegida en los ajustes del teléfono.':
      'The one chosen in your phone\'s settings.',
  'La que está elegida en los ajustes del teléfono: {0}.':
      'The one chosen in your phone\'s settings: {0}.',
  'Está instalada.':
      'It is installed.',
  'No está instalada.':
      'It is not installed.',
  'Probando…':
      'Testing…',
  'Sonó la voz del teléfono. Si no la oíste, sube el volumen o elige otra.':
      'The phone\'s voice played. If you didn\'t hear it, turn up the volume or choose another one.',
  'Sonó la voz de {0}. Si no la oíste, sube el volumen o elige otra.':
      'The {0} voice played. If you didn\'t hear it, turn up the volume or choose another one.',
  'Es una app aparte: «Speech Recognition & Synthesis», de Google. Instálala, baja la voz en chino en los ajustes de voz y toca Probar. En algunos teléfonos Huawei puede no funcionar. Mientras tanto suenan las grabaciones.':
      'It is a separate app: “Speech Recognition & Synthesis”, by Google. Install it, download the Chinese voice in the voice settings and tap Test. It may not work on some Huawei phones. Meanwhile, the recordings play.',
  'Tu teléfono no tiene ninguna voz instalada. Suenan las grabaciones.':
      'Your phone has no voice installed. The recordings play instead.',
  'Esa voz no habla chino. Quizá puedas bajar el chino en los ajustes de voz. Mientras tanto suenan las grabaciones.':
      'That voice doesn\'t speak Chinese. You may be able to download Chinese in the voice settings. Meanwhile, the recordings play.',
  'Esa voz no sonó, así que suenan las grabaciones. Toca Probar para intentarlo otra vez.':
      'That voice didn\'t play, so the recordings play instead. Tap Test to try again.',
  'La voz del teléfono no contesta, así que suenan las grabaciones. Cierra la app y ábrela para intentarlo otra vez.':
      'The phone\'s voice isn\'t responding, so the recordings play instead. Close the app and open it to try again.',
  'Voz':
      'Voice',
  'Quién lee las oraciones. Casi todas las palabras sueltas suenan con hablantes nativos.':
      'Who reads the sentences. Almost all single words play with native speakers.',
  'Voz del navegador':
      'Browser voice',
  'Voz del teléfono':
      'Phone voice',
  'Voz de Google':
      'Google voice',
  'Solo las grabaciones':
      'Recordings only',
  'Probar':
      'Test',
  'Ver en Google Play':
      'View on Google Play',
  'Ajustes de voz':
      'Voice settings',
  'Grabar la mía':
      'Record mine',
  'Oír las dos voces':
      'Hear both voices',
  'Voz sintética, no de una persona: Kokoro-82M v1.1 (huggingface.co/hexgrad/Kokoro-82M-v1.1-zh), con sherpa-onnx (github.com/k2-fsa/sherpa-onnx). Cada sílaba se le dictó con el pinyin de la app.':
      'A synthetic voice, not a person: Kokoro-82M v1.1 (huggingface.co/hexgrad/Kokoro-82M-v1.1-zh), with sherpa-onnx (github.com/k2-fsa/sherpa-onnx). Every syllable was dictated to it from the app’s pinyin.',
  'Modelo':
      'Model',
  'Velocidad de la voz':
      'Voice speed',
  'Se queda así en toda la app.':
      'It stays like this across the whole app.',
  'También con el botón «1×» de las lecciones. Para oír algo lento una sola vez, mantén presionado su botón de sonido.':
      'Also with the “1×” button in the lessons. To hear something slowly just once, press and hold its sound button.',
  'Escuchando lo que dijiste…':
      'Listening to what you said…',
  'Casi no te entendí. Dilo más cerca del teléfono, o más despacio.':
      'I could barely make that out. Try closer to the phone, or more slowly.',
  'Se entendió todo':
      'All of it came through',
  'Se entendió. Cuida esto:':
      'It came through. Watch this:',
  'Se entendieron {0} de {1} sílabas':
      '{0} of {1} syllables came through',
  'y {0} más':
      'and {0} more',
  'no se oyó':
      'not heard',
  'sonó {0}':
      'sounded like {0}',
  'Reconocer lo que dices':
      'Recognize what you say',
  'Al grabarte, te dice qué sílabas se entendieron y cuáles sonaron a otra cosa. Tu voz no sale del teléfono.':
      'When you record yourself, it tells you which syllables came through and which sounded like something else. Your voice never leaves the phone.',
  'sherpa-onnx y sus modelos (reconocer lo que dices)':
      'sherpa-onnx and its models (recognizing what you say)',
  'sherpa-onnx (github.com/k2-fsa/sherpa-onnx) y dos de sus modelos: zipformer-zh-en-3M (los sonidos con su tono) y streaming-zipformer-small-ctc-zh (los caracteres). Trabajan dentro del teléfono.':
      'sherpa-onnx (github.com/k2-fsa/sherpa-onnx) and two of its models: zipformer-zh-en-3M (the sounds with their tones) and streaming-zipformer-small-ctc-zh (the characters). They run inside the phone.',
  'Decirla en voz alta':
      'Say it out loud',
  'Te grabas y ves qué se entendió.':
      'Record yourself and see what came through.',
  'Te grabas y te comparas con el modelo.':
      'Record yourself and compare with the model.',
  'El sonido fue otro:':
      'The sound was different:',
  'Las oraciones y los textos de la app ya vienen grabados. Los libros que tú agregues, con la voz de tu teléfono y, si no suena, palabra por palabra.':
      'The app’s sentences and texts are already recorded. Books you add use your phone’s voice and, if it stays silent, word by word.',
  'Las oraciones y los textos de la app, completos. Los libros que tú agregues, palabra por palabra.':
      'The app’s sentences and texts, in full. Books you add, word by word.',
  'Oraciones y textos (audio)':
      'Sentences and texts (audio)',
  'Kokoro (voz de las oraciones y los textos)':
      'Kokoro (voice of the sentences and texts)',
};
