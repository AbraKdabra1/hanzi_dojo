// ─────────────────────────────────────────────────────────────────────────────
// capturas_web.mjs — La versión web en Chrome (Android) y en Safari (iPhone)
//
// Lo corre .github/workflows/web.yml con Playwright, sobre la app ya
// compilada y servida en http://localhost:8000/hanzi_dojo/. En cada
// navegador:
//   1. Primera vez: descarga y guarda la base; espera el botón "Continuar".
//   2. Capturas del camino, el primer paso de la unidad 1, Repasar y los
//      niveles para escribir.
//   3. Que el audio se pueda tocar (Ogg en Chrome; en Safari, CAF), y en
//      Chrome que un clic de verdad haga sonar una sílaba por el reproductor
//      que la app desbloquea en el primer toque (plataforma/reproductor.dart).
//   4. Segunda vez: abre desde lo guardado (IndexedDB), sin descargar.
//   5. Sin internet: abre igual (sw_hanzi.js; solo en Chrome, ver abajo).
//   6. La página de descarga (descargar/): su botón lleva a un APK de la
//      versión más reciente (o, en iPhone, ofrece la versión web primero),
//      y la de privacidad (privacidad/) existe.
//
// Uso: node herramientas/capturas_web.mjs <dirección> <carpeta de salida>
// ─────────────────────────────────────────────────────────────────────────────

import { mkdirSync, writeFileSync } from 'node:fs';
import { chromium, devices, webkit } from 'playwright';

const [, , direccion, salida] = process.argv;
const url = new URL(direccion);
url.searchParams.set('semantica', '1'); // ver main.dart: para encontrar los botones
mkdirSync(salida, { recursive: true });

// [nombre, motor, dispositivo, opciones del contexto]
const navegadores = [
  ['chrome_android', chromium, devices['Pixel 7'], {}],
  ['safari_iphone', webkit, devices['iPhone 15'], {}],
];

const resumen = [];
for (const [nombre, tipo, dispositivo, extra] of navegadores) {
  const registro = [];
  const anotar = (texto) => {
    const linea = `${new Date().toISOString().slice(11, 19)} ${texto}`;
    registro.push(linea);
    console.log(`[${nombre}] ${linea}`);
  };
  const navegador = await tipo.launch();
  const contexto = await navegador.newContext({
    ...dispositivo,
    locale: 'es-MX',
    timezoneId: 'America/Mexico_City',
    ...extra,
  });
  // Pedidos en curso (para saber cuál se queda colgado) y a otros servidores
  // (la versión web solo debería pedir a Google Fonts letras que no trae).
  const enCurso = new Map();
  let pagina;
  const nuevaPagina = async () => {
    if (pagina) await pagina.close();
    enCurso.clear();
    pagina = await contexto.newPage();
    pagina.on('console', (m) => {
      if (!m.text().includes('GL Driver Message')) anotar(`[consola ${m.type()}] ${m.text()}`);
    });
    pagina.on('pageerror', (e) => anotar(`[error de página] ${e.message}`));
    pagina.on('request', (r) => {
      enCurso.set(r, Date.now());
      if (!r.url().startsWith(url.origin) && !r.url().startsWith('blob:') && !r.url().startsWith('data:')) {
        anotar(`[fuera del sitio] ${r.method()} ${r.url()}`);
      }
    });
    pagina.on('requestfinished', (r) => enCurso.delete(r));
    pagina.on('requestfailed', (r) => {
      enCurso.delete(r);
      anotar(`[falló] ${r.url()} ${r.failure()?.errorText ?? ''}`);
    });
  };
  await nuevaPagina();
  const diagnostico = async () => {
    for (const [r, desde] of enCurso) {
      anotar(`[sin terminar] ${r.method()} ${r.url()} (desde hace ${((Date.now() - desde) / 1000).toFixed(0)} s)`);
    }
    const estado = await pagina
      .evaluate(async () => ({
        sw: navigator.serviceWorker?.controller?.scriptURL ?? 'ninguno',
        bases: (await indexedDB.databases?.())?.map((b) => `${b.name} v${b.version}`).join(', ') ?? '?',
        // Lo que ve la accesibilidad (así se encuentran los botones).
        semantica: [...document.querySelectorAll('flt-semantics')]
          .map((e) => `${e.getAttribute('role') ?? ''}:${e.getAttribute('aria-label') ?? e.textContent ?? ''}`)
          .filter((t) => t.length > 1)
          .slice(0, 40),
      }))
      .catch((e) => ({ error: e.message }));
    anotar(`[estado] ${JSON.stringify(estado)}`);
  };
  // Cuánto tarda en quedar guardada la base en IndexedDB: una lectura espera a
  // que termine la escritura en curso.
  const esperarGuardado = async () => {
    const r = await pagina.evaluate(
      () =>
        new Promise((listo) => {
          const t0 = performance.now();
          const abierta = indexedDB.open('sqflite_databases');
          abierta.onerror = () => listo({ error: String(abierta.error) });
          abierta.onsuccess = () => {
            const db = abierta.result;
            const cuenta = db.transaction(['blocks'], 'readonly').objectStore('blocks').count();
            cuenta.onsuccess = () => {
              listo({ bloques: cuenta.result, ms: Math.round(performance.now() - t0) });
              db.close();
            };
            cuenta.onerror = () => listo({ error: String(cuenta.error) });
          };
        }),
    );
    anotar(`guardado en IndexedDB: ${JSON.stringify(r)}`);
    resumen.push(`${nombre} · base guardada: ${r.bloques} bloques, ${(r.ms / 1000).toFixed(1)} s después de abrir`);
  };

  const captura = async (archivo) => {
    await pagina.screenshot({ path: `${salida}/${nombre}_${archivo}.png` });
    anotar(`captura ${archivo}`);
  };
  const tocar = async (texto) => {
    // El botón puede tener el texto tal cual o, en las tarjetas, junto con el
    // subtítulo (en el texto o en aria-label): basta con que empiece con él.
    const inicio = new RegExp(`(^|\\n)\\s*${texto}`); // también tras un emoji ("📚\\nNiveles HSK")
    const opciones = [
      pagina.getByText(texto, { exact: true }),
      pagina.getByRole('button', { name: inicio }),
      pagina.locator(`flt-semantics[aria-label*="${texto}"]`),
      pagina.getByText(inicio),
    ];
    for (const opcion of opciones) {
      if ((await opcion.count()) > 0) {
        await opcion.first().click({ timeout: 15000 });
        await pagina.waitForTimeout(2500);
        return;
      }
    }
    throw new Error(`No encontré "${texto}"`);
  };
  // El botón del camino se lee entero («Continuar Unidad 1: Oír»).
  const botonContinuar = () => pagina.getByRole('button', { name: /^\s*Continuar/ }).first();
  // Las pantallas que se abren encima tapan las cuatro pestañas.
  const otraPantalla = () => pagina.getByRole('tablist').waitFor({ state: 'hidden', timeout: 15000 });

  const abrir = async (paso, limite) => {
    const inicio = Date.now();
    await pagina.goto(url.href, { waitUntil: 'load' });
    await botonContinuar().waitFor({ timeout: limite });
    const segundos = ((Date.now() - inicio) / 1000).toFixed(1);
    anotar(`${paso}: "Continuar" a los ${segundos} s`);
    resumen.push(`${nombre} · ${paso}: ${segundos} s`);
    await pagina.waitForTimeout(3000); // la rama del ciruelo termina de crecer
  };

  let pasos = 0;
  const paso = async (titulo, hacer) => {
    try {
      await hacer();
      pasos++;
    } catch (e) {
      anotar(`✗ ${titulo}: ${e.message.split('\n')[0]}`);
      resumen.push(`${nombre} · ✗ ${titulo}`);
      await diagnostico();
      await captura(`error_${titulo.replace(/\W+/g, '_')}`).catch(() => {});
    }
  };

  await paso('primera vez', async () => {
    // La primera vez sale el tutorial: se captura y se omite.
    const inicio = Date.now();
    await pagina.goto(url.href, { waitUntil: 'load' });
    await pagina.getByText('Omitir', { exact: true }).first().waitFor({ timeout: 240000 });
    anotar(`tutorial a los ${((Date.now() - inicio) / 1000).toFixed(1)} s`);
    await pagina.waitForTimeout(1500);
    await captura('00_tutorial');
    await tocar('Omitir');
    // Luego, la pregunta de «Chino desde cero»: se captura y también se omite.
    await pagina.getByText('Empezar desde cero', { exact: true }).first().waitFor({ timeout: 30000 });
    await pagina.waitForTimeout(1500);
    await captura('00b_desde_cero');
    await tocar('Omitir');
    // Que se vea el inicio y que «visto» quede guardado antes de recargar
    // (WebKit a veces recargaba antes de que IndexedDB terminara de escribir).
    await botonContinuar().waitFor({ timeout: 60000 });
    await pagina.waitForTimeout(2000);
    await abrir('primera vez', 240000);
    await captura('01_inicio');
    await esperarGuardado();
  });
  await paso('pantallas', async () => {
    await tocar('Continuar');
    await otraPantalla();
    await captura('02_paso');
    await abrir('de vuelta al camino', 90000);
    await pagina.getByRole('tab', { name: 'Repasar' }).first().click({ timeout: 15000 });
    await pagina.waitForTimeout(2500);
    await captura('03_repasar');
    await tocar('Escribir por nivel');
    await otraPantalla();
    await captura('04_niveles');
  });
  await paso('audio', async () => {
    const audio = await pagina.evaluate(async () => {
      const a = document.createElement('audio');
      const r = await fetch('assets/assets/audio/silabas/ma1.opus');
      return {
        ogg: a.canPlayType('audio/ogg; codecs=opus'),
        caf: a.canPlayType('audio/x-caf; codecs=opus'),
        ma1: `${r.status} ${(await r.arrayBuffer()).byteLength} bytes`,
      };
    });
    anotar(`audio: Ogg Opus "${audio.ogg}", CAF Opus "${audio.caf}", ma1 ${audio.ma1}`);
    resumen.push(`${nombre} · audio: ogg="${audio.ogg}" caf="${audio.caf}"`);
  });
  // Un clic de verdad (no un toque simulado por código) que toca una sílaba
  // por el mismo camino que los botones de la app. El WebKit de Playwright
  // en Linux no toca Opus ni CAF: ahí no se prueba.
  if (tipo === webkit) {
    anotar('sonido: no se prueba en WebKit de Playwright (no toca Opus ni CAF)');
    pasos++;
  } else await paso('sonido', async () => {
    await pagina.evaluate(() => {
      window.__sono = false;
      window.__resultado = '';
      window.meiziAudio.addEventListener('playing', () => { window.__sono = true; });
      const boton = document.createElement('button');
      boton.id = 'probar-sonido';
      boton.textContent = '🔊';
      boton.style.cssText = 'position:fixed;top:0;left:0;z-index:99999;width:44px;height:44px';
      boton.onclick = () => {
        window.__resultado = 'pendiente';
        window.meiziProbarSonido().then((r) => { window.__resultado = String(r); }, (e) => { window.__resultado = 'error: ' + e; });
      };
      document.body.appendChild(boton);
    });
    await pagina.click('#probar-sonido');
    await pagina.waitForFunction(() => window.__resultado && window.__resultado !== 'pendiente', null, { timeout: 20000 });
    const r = await pagina.evaluate(() => ({
      resultado: window.__resultado,
      sono: window.__sono,
      desbloqueado: !!window.meiziAudioListo,
      archivo: (window.meiziAudio.src || '').split('/').slice(-2).join('/'),
    }));
    anotar(`sonido: ${JSON.stringify(r)}`);
    if (r.resultado !== 'true' || !r.sono) throw new Error(`no sonó: ${JSON.stringify(r)}`);
    await pagina.evaluate(() => document.getElementById('probar-sonido')?.remove());
  });
  await paso('segunda vez', async () => {
    // Como al cerrar la app y volver a abrirla: otra pestaña.
    await nuevaPagina();
    await abrir('segunda vez', 90000);
    await captura('05_segunda_vez');
  });
  // El WebKit de Playwright en Linux no corre service workers (Safari en
  // iPhone sí): ahí la prueba sin internet solo aplica a Chrome.
  if (tipo === webkit) {
    anotar('sin internet: no se prueba en WebKit de Playwright (sin service workers)');
    pasos++;
  } else await paso('sin internet', async () => {
    // Dar tiempo a que el service worker termine de guardar.
    await pagina.waitForTimeout(3000);
    await contexto.setOffline(true);
    try {
      await nuevaPagina();
      await abrir('sin internet', 90000);
      await captura('06_sin_internet');
    } finally {
      await contexto.setOffline(false); // si falla, que no arrastre a lo que sigue
    }
  });

  await paso('descarga', async () => {
    await nuevaPagina();
    // A las máquinas de Actions GitHub a veces les niega la pregunta (403: la
    // hacen muchos desde la misma dirección). Entonces toca ver el plan B.
    let negada = false;
    pagina.on('response', (r) => {
      if (r.url().startsWith('https://api.github.com/') && [403, 429].includes(r.status())) negada = true;
    });
    await pagina.goto(new URL('descargar/', direccion).href, { waitUntil: 'load' });
    // Pregunta a GitHub cuál es la versión más reciente: el botón cambia a
    // su APK. (Si GitHub no respondiera, el botón lleva a la lista.)
    const apk = pagina.locator('#apk');
    await pagina.waitForFunction(() => document.getElementById('version')?.textContent, null, { timeout: 30000 });
    const destino = await apk.getAttribute('href');
    const version = await pagina.locator('#version').textContent();
    anotar(`descarga: ${version} → ${destino}`);
    if (negada) {
      anotar('descarga: GitHub no dejó preguntar la versión; el botón debe llevar a la lista');
      if (!/\/hanzi_dojo\/releases$/.test(destino)) throw new Error(`el botón no lleva a la lista: ${destino}`);
    } else if (!/_arm64\.apk$/.test(destino)) {
      throw new Error(`el botón no lleva a un APK: ${destino}`);
    }
    const plataforma = await pagina.evaluate(() => document.body.dataset.plataforma);
    anotar(`descarga: plataforma ${plataforma}`);
    await pagina.waitForTimeout(1000);
    await captura('07_descarga');
    // El aviso de privacidad que enlazan las tiendas.
    await pagina.goto(new URL('privacidad/', direccion).href, { waitUntil: 'load' });
    const titulo = await pagina.title();
    anotar(`privacidad: ${titulo}`);
    if (!/privacidad/i.test(titulo)) throw new Error(`la página de privacidad no está: ${titulo}`);
  });

  anotar(`pasos completos: ${pasos} de 7`);
  resumen.push(`${nombre} · pasos completos: ${pasos} de 7`);
  writeFileSync(`${salida}/registro_${nombre}.txt`, registro.join('\n') + '\n');
  await navegador.close();
}

writeFileSync(`${salida}/resumen_navegadores.txt`, resumen.join('\n') + '\n');
console.log(resumen.join('\n'));
