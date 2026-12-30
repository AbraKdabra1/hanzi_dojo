"""
decodificar.py
──────────────
Convierte las grabaciones de assets/audio (Opus) en sonido sin comprimir, para
que entrenar.dart saque la curva de su tono.

No necesita instalar nada: quien decodifica es un navegador (Edge, Chrome…).
Este programa sirve las grabaciones en 127.0.0.1, el navegador las abre, las
convierte y las devuelve. Nada sale de la computadora.

    python herramientas_datos/tonos/decodificar.py <carpeta de salida>

y luego abrir http://127.0.0.1:8791/ hasta que la página diga «Listo» (medio
minuto). También sirve sin ventana:

    msedge --headless=new --user-data-dir=<carpeta vacía> http://127.0.0.1:8791/

Deja en la carpeta (unos 260 MB; no va al repositorio):
    pcm.bin        todas las grabaciones seguidas: 16,000 muestras por segundo,
                   16 bits, una pista
    pcm.tsv        grabación <tab> dónde empieza (bytes) <tab> cuántas muestras
    palabras.tsv   palabra <tab> pinyin con número (de contenido.db)

Solo usa la biblioteca estándar de Python.
"""

import http.server
import os
import sqlite3
import sys
import threading

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
AUDIO = os.path.join(RAIZ, "assets", "audio")
PUERTO = 8791

PAGINA = """<!doctype html><meta charset="utf-8"><title>Decodificar</title><p id="p">…</p><script>
(async () => {
  const p = document.getElementById('p');
  const rutas = (await (await fetch('/lista')).text()).split('\\n');
  const audio = new OfflineAudioContext(1, 1, 16000);
  let sigue = 0, fallas = 0;
  async function obrero() {
    while (sigue < rutas.length) {
      const k = sigue++;
      let q = new Int16Array(0);
      try {
        const datos = await (await fetch('/audio/' + rutas[k])).arrayBuffer();
        const f = (await audio.decodeAudioData(datos)).getChannelData(0);
        q = new Int16Array(f.length);
        for (let j = 0; j < f.length; j++) q[j] = Math.max(-32768, Math.min(32767, f[j] * 32767));
      } catch (e) { fallas++; }
      await fetch('/pcm/' + k, {method: 'POST', body: q.buffer});
      if (k % 200 === 0) p.textContent = k + ' de ' + rutas.length;
    }
  }
  await Promise.all([1, 2, 3, 4, 5, 6].map(obrero));
  await fetch('/fin/' + fallas, {method: 'POST', body: ''});
  p.textContent = 'Listo';
})();
</script>"""


def rutas_de_audio():
    def lineas(nombre):
        with open(os.path.join(AUDIO, nombre), encoding="utf-8") as f:
            return [l for l in f.read().splitlines() if l]

    rutas = ["silabas/" + s for s in lineas("silabas.txt")]
    rutas += ["palabras/" + "-".join(f"{ord(c):x}" for c in p) for p in lineas("palabras.txt")]
    return [r for r in rutas if os.path.exists(os.path.join(AUDIO, r + ".opus"))]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    salida = sys.argv[1]
    os.makedirs(salida, exist_ok=True)

    base = sqlite3.connect(os.path.join(RAIZ, "assets", "db", "contenido.db"))
    with open(os.path.join(salida, "palabras.tsv"), "w", encoding="utf-8", newline="\n") as f:
        for palabra, pinyin in base.execute("SELECT palabra, pinyin_num FROM palabras WHERE audio = 1"):
            f.write(f"{palabra}\t{pinyin}\n")
    base.close()

    rutas = rutas_de_audio()
    conocidas = set(rutas)
    candado = threading.Lock()
    pcm = open(os.path.join(salida, "pcm.bin"), "wb")
    indice = open(os.path.join(salida, "pcm.tsv"), "w", encoding="utf-8", newline="\n")

    class Atender(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *args):
            pass

        def _responder(self, datos, tipo="text/plain; charset=utf-8"):
            self.send_response(200)
            self.send_header("Content-Type", tipo)
            self.send_header("Content-Length", str(len(datos)))
            self.end_headers()
            self.wfile.write(datos)

        def do_GET(self):
            if self.path == "/":
                self._responder(PAGINA.encode(), "text/html; charset=utf-8")
            elif self.path == "/lista":
                self._responder("\n".join(rutas).encode())
            elif self.path.startswith("/audio/") and self.path[7:] in conocidas:
                with open(os.path.join(AUDIO, self.path[7:] + ".opus"), "rb") as f:
                    self._responder(f.read(), "audio/ogg")
            else:
                self.send_error(404)

        def do_POST(self):
            datos = self.rfile.read(int(self.headers.get("Content-Length", 0)))
            if self.path.startswith("/pcm/"):
                with candado:
                    indice.write(f"{rutas[int(self.path[5:])]}\t{pcm.tell()}\t{len(datos) // 2}\n")
                    pcm.write(datos)
            self._responder(b"")
            if self.path.startswith("/fin/"):
                print(f"{len(rutas)} grabaciones; no se pudieron abrir: {self.path[5:]}")
                threading.Thread(target=servidor.shutdown).start()

    servidor = http.server.ThreadingHTTPServer(("127.0.0.1", PUERTO), Atender)
    print(f"{len(rutas)} grabaciones. Abre http://127.0.0.1:{PUERTO}/", flush=True)
    servidor.serve_forever()
    pcm.close()
    indice.close()


if __name__ == "__main__":
    main()
