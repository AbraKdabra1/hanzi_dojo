# Aviso de privacidad de Meizi Hanzi

*Vigente desde diciembre de 2026.*

Meizi Hanzi es una app gratuita y de código abierto (GPL-3.0) para aprender a
escribir caracteres chinos. **No recopila, no envía y no vende ningún dato.**

## Qué guarda y dónde

Todo se guarda **solo en tu teléfono**, en la carpeta privada de la app:

- tu avance (qué caracteres y palabras estudiaste, cuándo te toca repasarlos);
- tu historial de práctica (para las estadísticas, la racha y los logros);
- tus ajustes y los libros que agregues;
- un registro de errores de la app (los últimos 50), para que puedas copiarlo
  si quieres reportar un problema.

Nadie más tiene acceso a esa información, ni siquiera quien hizo la app.

## La voz que lee

Las oraciones y los textos de la app vienen grabados. Los libros que tú agregues los
puede leer la voz de tu teléfono o la de Google, si la instalas; también todo lo
demás, si así lo eliges (Ajustes → Voz). Son de otras empresas y tienen sus
propias reglas de privacidad: algunas usan internet para leer, así que reciben
el texto que se lee. Si prefieres que no salga nada, elige **Solo las
grabaciones**.

## Tu voz

En «Tu tono», en «Sonidos parecidos» y al decir los diálogos del camino o las
frases esenciales puedes grabarte. Es opcional: todo se puede hacer sin grabar
nada.

- El micrófono se abre **solo cuando tocas el botón de grabar** y se cierra
  cuando te callas, cuando lo tocas otra vez o si sales de la app.
- La grabación se queda **en la memoria del teléfono**: la app la analiza ahí
  mismo, te la deja oír y la borra al pasar a la siguiente. No se guarda en
  ningún archivo, no se envía a nadie y no va en los respaldos ni en los
  reportes de problemas.
- Para decirte qué se entendió, la escuchan dos modelos que vienen **dentro de
  la app**: no usan internet. Se apaga en Ajustes → Reconocer lo que dices.
- Lo único que se guarda es el resultado, como en los demás ejercicios: qué
  palabra era, si salió el tono y a cuál se pareció.

## Internet

La app **funciona sin internet** y no usa cuentas, anuncios, analítica ni
servicios de terceros. Las grabaciones de pronunciación y todo el contenido
vienen dentro de la app.

Tiene permiso de internet **solo para las versiones nuevas**, y solo si
tú lo aceptas (se pregunta una vez; se cambia en Ajustes → Versiones nuevas).
Si lo aceptas, una vez al día pide a GitHub la lista pública de versiones de
la app, la misma página que cualquiera puede abrir, para saber si hay una
más nueva. Esa consulta no lleva nada tuyo: ni tu progreso, ni tus ajustes,
ni un identificador. Como cualquier conexión, GitHub ve la dirección IP del
teléfono.

En Android, si tocas «Actualizar», la app baja de GitHub el archivo de esa
versión, comprueba que sea el oficial y abre el instalador de Android, que
siempre te pide confirmar. Nunca baja ni instala nada por su cuenta. El
archivo se borra al terminar de actualizar.

Las versiones de tienda (Google Play, F-Droid, Huawei AppGallery) no hacen
nada de esto: ahí la tienda se encarga de actualizar.

«Enviar mi opinión» arma en el teléfono un resumen de cómo usas la app
(días de uso, repasos, secciones, trazos que reportaste como mal marcados,
errores de la app). Lo ves completo y solo sale si tú lo compartes, con la app
que tú elijas.

Cuando tocas «Reportar un problema», la app abre tu navegador con un
formulario de GitHub ya lleno; tú decides si lo envías y ves exactamente qué
contiene.

«Apoyar el proyecto» abre en tu navegador la página de PayPal del autor. La
app no envía nada: si donas o no, y cuánto, solo lo sabe PayPal.

## Permisos

| Permiso | Para qué |
|---|---|
| Notificaciones | Solo si activas el recordatorio diario o el carácter del día. |
| Ejecutar al iniciar el teléfono | Volver a programar el recordatorio después de reiniciar. |
| Micrófono | Grabarte para comparar tu pronunciación, solo cuando tocas el botón de grabar (ver «Tu voz»). Se pide la primera vez que lo tocas; si dices que no, lo demás funciona igual. |
| Internet | Solo el aviso de versión nueva, si lo aceptas, y bajarla cuando tocas «Actualizar» (ver arriba). |
| Instalar apps desconocidas | Abrir el instalador de Android con la versión nueva de Meizi Hanzi. Android te lo pregunta la primera vez que actualizas desde la app; si dices que no, puedes bajarla con el navegador. Las versiones de tienda no lo piden. |
| Ver el estado de la red | Lo incluye el reproductor de audio de Android que usa la app; la app no lo usa (todo su audio viene dentro de ella). |

Para exportar tu progreso, abrir un libro o guardar una imagen, la app usa el
selector de archivos del sistema: solo accede al archivo que tú elijas.

## Compartir

La tarjeta de progreso solo sale del teléfono si tú la compartes, con la app
que tú elijas.

## Borrar tus datos

Desinstalar la app borra todo. Si quieres conservarlo, antes usa
Ajustes → Tus datos → Exportar progreso.

## Versión web

La versión que se abre en el navegador ([web.md](web.md)) guarda lo mismo,
pero dentro del navegador (IndexedDB) en lugar de la carpeta de la app; borrar
los datos del sitio, o quitar el ícono de la pantalla de inicio en iPhone, lo
borra. Como es una página web, la sirve GitHub Pages, que recibe la dirección
IP de quien la abre, y el motor de Flutter descarga de Google Fonts su
tipografía base y las letras poco comunes que la app no trae. Tu progreso
nunca sale del navegador, y tu voz tampoco: el navegador te pide permiso para
el micrófono y la grabación se analiza en la misma página.

La página de descarga (https://abrakdabra1.github.io/hanzi_dojo/descargar/)
también la sirve GitHub Pages. Al abrirla pregunta a GitHub cuál es la versión
más reciente, para que el botón baje esa; no cuenta visitas ni descargas y no
usa cookies.

## Contacto

Dudas o sugerencias: <https://github.com/AbraKdabra1/hanzi_dojo/issues>
