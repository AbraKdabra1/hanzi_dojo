"""
construir_db.py
───────────────
Arma la base de datos de CONTENIDO de la app (assets/db/contenido.db) a
partir de las fuentes originales que están en herramientas_datos/fuentes/.

La app ya no lee JSON al arrancar: copia este archivo .db una sola vez y lo
consulta directamente. Por eso el arranque es inmediato.

Uso (desde la raíz del proyecto):
    python herramientas_datos/construir_db.py
    python herramientas_datos/validar_db.py      ← siempre después

Qué fuente aporta qué:
    make-me-a-hanzi  graphics.txt    → contornos SVG de cada trazo y "medianas"
                                       (la línea central, para evaluar el trazo)
                     dictionary.txt  → lectura más usual (Unihan kMandarin)
    CC-CEDICT        cedict_ts.u8    → significados en inglés
    HSK 3.0          hsk30-chars.csv → nivel oficial (GF 0025-2021), nivel de
                                       escritura a mano y cuántas palabras HSK
                                       usan el carácter (orden de estudio)
                     hsk30.csv       → lectura oficial de los caracteres que
                                       son palabra por sí solos (了 = le) y
                                       el vocabulario (tabla palabras)
    Unihan           kRSUnicode      → radical Kangxi de cada carácter
    Propias          radicales_kangxi.tsv, traducciones/*.tsv
                     libros/*.txt + libros_generado.json → sección «Leer»
                     (ver libros.py; el pinyin lo agrega preparar_libros.py)
                     libros/preguntas.json → preguntas de comprensión
                     temas/*.txt → «HSK 7-9, por temas» (ver temas.py)
                     frases/frases_esenciales.tsv → Practicar «Frases esenciales»
                     camino/hskN.txt + palabras_hskN.tsv → «El camino»
                     (unidades, gramática y diálogos; ver camino.py)
                     curvas_tono.tsv            → «Tu tono» (la curva de cada
                     palabra grabada; ver tonos/entrenar.dart)
    OpenCC          TSCharacters.txt → tradicional → simplificado (para
                                       consultar caracteres de libros propios)
    Python (stdlib)  códec gb18030    → tabla para leer archivos TXT en GBK

Solo usa la biblioteca estándar de Python.
"""

import csv
import hashlib
import json
import os
import re
import sqlite3
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import camino
import temas
from pinyin_util import acentos_a_num, normalizar_num, num_a_acentos, sin_tono  # noqa: E402

# ─── Rutas ────────────────────────────────────────────────────────────────────
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FUENTES = os.path.join(RAIZ, "herramientas_datos", "fuentes")
SALIDA_DB = os.path.join(RAIZ, "assets", "db", "contenido.db")
SALIDA_VERSION = os.path.join(RAIZ, "lib", "datos", "version_contenido.dart")

GRAPHICS = os.path.join(FUENTES, "makemeahanzi", "graphics.txt")
DICTIONARY = os.path.join(FUENTES, "makemeahanzi", "dictionary.txt")
CEDICT = os.path.join(FUENTES, "cedict", "cedict_ts.u8")
HSK_CARACTERES = os.path.join(FUENTES, "hsk30", "hsk30-chars.csv")
HSK_PALABRAS = os.path.join(FUENTES, "hsk30", "hsk30.csv")
UNIHAN = os.path.join(FUENTES, "unihan", "unihan_krsunicode.txt")
RADICALES = os.path.join(FUENTES, "radicales_kangxi.tsv")
SIGNIFICADOS_ES = os.path.join(FUENTES, "traducciones", "significados_es.tsv")
ORACIONES = os.path.join(FUENTES, "oraciones", "cmn_sen_db_2.tsv")
EJEMPLOS_SELECCION = os.path.join(FUENTES, "traducciones", "ejemplos_seleccion.tsv")
EJEMPLOS_ES = os.path.join(FUENTES, "traducciones", "ejemplos_es.tsv")
EJEMPLOS_PINYIN = os.path.join(FUENTES, "traducciones", "ejemplos_pinyin.tsv")
PALABRAS_ES = os.path.join(FUENTES, "traducciones", "palabras_es.tsv")
LISTA_AUDIO_PALABRAS = os.path.join(RAIZ, "assets", "audio", "palabras.txt")
LISTA_SILABAS = os.path.join(RAIZ, "assets", "audio", "silabas.txt")
OPENCC_TS = os.path.join(FUENTES, "opencc", "TSCharacters.txt")
FRASES = os.path.join(FUENTES, "frases", "frases_esenciales.tsv")
CURVAS = os.path.join(FUENTES, "curvas_tono.tsv")

# Situaciones de las frases esenciales, en el orden en que se muestran.
SITUACIONES = ("saludos", "cortesia", "presentarse", "comunicarse",
               "compras", "comida", "transporte", "emergencias")

# Caracteres del bloque "CJK Radicals Supplement" (formas de radical sin
# código propio en Unihan): se asignan a mano a su radical Kangxi.
RADICAL_SUPLEMENTO = {
    "⺀": 15, "⺈": 18, "⺊": 25, "⺌": 42, "⺍": 42, "⺗": 61,
    "⺮": 118, "⺳": 122, "⺼": 130,
}

# Significados de CC-CEDICT que NO sirven como definición principal.
NO_SIRVE = re.compile(
    r"^(variant of|old variant of|japanese variant of|archaic variant of|"
    r"erhua variant of|see |used in|surname|\(archaic\)|\(old\)|abbr\. for|"
    r"also pr\.|taiwan pr\.|cl:)",
    re.IGNORECASE,
)
MAX_ACEPCIONES_EN = 6


# ═════════════════════════════════════════════════════════════════════════════
# 1. LECTURA DE FUENTES
# ═════════════════════════════════════════════════════════════════════════════

def leer_graphics():
    """carácter → (lista de contornos SVG, lista de medianas)."""
    datos = {}
    with open(GRAPHICS, encoding="utf-8") as f:
        for linea in f:
            if linea.strip():
                e = json.loads(linea)
                datos[e["character"]] = (e["strokes"], e["medians"])
    return datos


def leer_dictionary():
    """carácter → entrada de make-me-a-hanzi (pinyin, definition, ...)."""
    datos = {}
    with open(DICTIONARY, encoding="utf-8") as f:
        for linea in f:
            if linea.strip():
                e = json.loads(linea)
                datos[e["character"]] = e
    return datos


def leer_cedict():
    """carácter simplificado → lista de (orden, pinyin_num, acepciones)."""
    patron = re.compile(r"^(\S+) (\S+) \[([^\]]+)\] /(.*)/\s*$")
    datos = defaultdict(list)
    with open(CEDICT, encoding="utf-8") as f:
        for i, linea in enumerate(f):
            if linea.startswith("#"):
                continue
            m = patron.match(linea.rstrip("\n"))
            if not m:
                continue
            _trad, simp, pinyin, acepciones = m.groups()
            if len(simp) == 1:
                datos[simp].append((i, pinyin, [a.strip() for a in acepciones.split("/")]))
    return datos


def leer_hsk_caracteres():
    """carácter → dict(nivel, nivel_escritura, frecuencia, orden_oficial)."""
    datos = {}
    with open(HSK_CARACTERES, encoding="utf-8") as f:
        for orden, fila in enumerate(csv.DictReader(f)):
            nivel = 7 if fila["Level"] == "7-9" else int(fila["Level"])
            escritura = int(fila["WritingLevel"]) if fila["WritingLevel"] else None
            datos[fila["Hanzi"]] = {
                "nivel": nivel,
                "nivel_escritura": escritura,
                "frecuencia": int(fila["Freq"] or 0),
                "orden": orden,
            }
    return datos


def leer_lecturas_hsk():
    """
    carácter → lecturas oficiales (con números) cuando el carácter aparece
    como palabra por sí solo en la lista de vocabulario HSK 3.0, ordenadas por
    nivel (la del nivel más bajo primero). Ej.: 地 → ['de5', 'di4'].
    """
    lecturas = defaultdict(list)
    with open(HSK_PALABRAS, encoding="utf-8") as f:
        filas = list(csv.DictReader(f))

    def nivel(fila):
        return 7 if fila["Level"] == "7-9" else int(fila["Level"])

    for fila in sorted(filas, key=nivel):
        palabras = fila["Simplified"].split("|")
        pinyins = fila["Pinyin"].split("|")
        if len(palabras) != len(pinyins):
            continue
        for palabra, py in zip(palabras, pinyins):
            # Afijos con ejemplo, como 子（桌子） o 们（朋友们）: no son la lectura
            # del carácter suelto; se obtienen de las palabras (ver abajo).
            if "（" in palabra or "(" in palabra:
                continue
            palabra = re.sub(r"\d", "", palabra).strip()
            # Algunas lecturas traen un ejemplo o una alternativa:
            # "dì (dì-èr)" → "dì";  "shéi/shuí" → "shéi".
            py = re.split(r"[\s(（/]", py.strip())[0]
            if len(palabra) == 1 and py:
                num = acentos_a_num(py)
                if num not in lecturas[palabra]:
                    lecturas[palabra].append(num)
    return dict(lecturas)


def silabas_validas(cedict):
    """Todas las sílabas pinyin sin tono que existen (hao, lv, zhuang…)."""
    silabas = set()
    for entradas in cedict.values():
        for _orden, py, _acs in entradas:
            s = re.sub(r"\d", "", normalizar_num(py))
            if s.isalpha():
                silabas.add(s)
    silabas.update({"r", "er", "n", "ng", "m", "hm", "hng"})
    return silabas


def partir_pinyin(pinyin_acentos, n_caracteres, validas):
    """
    Parte el pinyin de una palabra en sílabas con número de tono, una por
    carácter: "zhùmíng", 2 → ["zhu4", "ming2"]. Devuelve None si no cuadra.
    """
    silabas = silabas_de_pinyin(pinyin_acentos, validas)
    return silabas if silabas is not None and len(silabas) == n_caracteres else None


def silabas_de_pinyin(pinyin_acentos, validas):
    """
    Sílabas con número de tono de un pinyin con acentos, sin saber cuántas
    son: "wǎn'ān" → ["wan3", "an1"]. Devuelve None si algo no es pinyin.
    """
    trozos = [t for t in re.split(r"[\s'’\-·]+", pinyin_acentos.strip().lower()) if t]
    silabas = []
    for trozo in trozos:
        # Cada letra con su tono (si la letra lleva acento).
        letras = [acentos_a_num(ch) for ch in trozo]           # "ǎ" → "a3", "h" → "h5"
        planas = "".join(l[:-1] for l in letras)
        tonos = [int(l[-1]) for l in letras]
        # Programación dinámica: partir "planas" en sílabas válidas.
        mejor = {0: []}
        for i in range(len(planas)):
            if i not in mejor:
                continue
            for j in range(i + 1, min(len(planas), i + 6) + 1):
                if planas[i:j] in validas and j not in mejor:
                    mejor[j] = mejor[i] + [(i, j)]
        if len(planas) not in mejor:
            return None
        for i, j in mejor[len(planas)]:
            tono = next((x for x in tonos[i:j] if x != 5), 5)
            silabas.append(f"{planas[i:j]}{tono}")
    return silabas


def leer_lecturas_en_palabras(validas):
    """
    carácter → Counter de lecturas según las palabras HSK que lo contienen.
    Ej.: 觉 aparece en 觉得 (jué) y en 睡觉 (jiào).
    """
    lecturas = defaultdict(dict)   # carácter → {lectura: (nivel mínimo, veces)}
    with open(HSK_PALABRAS, encoding="utf-8") as f:
        for fila in csv.DictReader(f):
            nivel = 7 if fila["Level"] == "7-9" else int(fila["Level"])
            palabras = fila["Simplified"].split("|")
            pinyins = fila["Pinyin"].split("|")
            if len(palabras) != len(pinyins):
                continue
            for palabra, py in zip(palabras, pinyins):
                palabra = re.sub(r"[（(].*?[)）]|\d|…", "", palabra).strip()
                py = re.split(r"[(（/]", py.strip())[0]
                if not palabra or not all("\u3400" <= ch <= "\u9fff" for ch in palabra):
                    continue
                silabas = None
                if len(palabra) > 1 and palabra.endswith("儿") and py.endswith("r"):
                    # Erhua: 这儿 zhèr, 模特儿 mótèr → el 儿 no es sílaba propia.
                    silabas = partir_pinyin(py[:-1], len(palabra) - 1, validas)
                    if silabas:
                        palabra = palabra[:-1]
                if not silabas:
                    silabas = partir_pinyin(py, len(palabra), validas)
                if silabas:
                    for ch, s in zip(palabra, silabas):
                        if s.startswith("r") and len(s) == 2:   # erhua (一点儿 → r)
                            continue
                        nv, veces = lecturas[ch].get(s, (99, 0))
                        lecturas[ch][s] = (min(nv, nivel), veces + 1)
    return lecturas


def leer_unihan():
    """carácter → (número de radical Kangxi, trazos además del radical)."""
    datos = {}
    with open(UNIHAN, encoding="utf-8") as f:
        for linea in f:
            if linea.startswith("#") or not linea.strip():
                continue
            _cp, c, valor = linea.rstrip("\n").split("\t")
            primero = valor.split()[0]                 # p. ej. "149'.7"
            m = re.match(r"(\d+)'*\.(-?\d+)", primero)
            if m:
                datos[c] = (int(m.group(1)), int(m.group(2)))
    return datos


def leer_radicales():
    """Lista de dicts con las columnas de radicales_kangxi.tsv."""
    with open(RADICALES, encoding="utf-8") as f:
        lineas = [l for l in f if not l.startswith("#")]
    return list(csv.DictReader(lineas, delimiter="\t"))


def leer_tsv_simple(ruta, columnas):
    """Lee un TSV con encabezado; si no existe devuelve lista vacía."""
    if not os.path.exists(ruta):
        return []
    with open(ruta, encoding="utf-8") as f:
        lineas = [l for l in f if not l.startswith("#")]
    filas = list(csv.DictReader(lineas, delimiter="\t", quoting=csv.QUOTE_NONE))
    for fila in filas:
        for col in columnas:
            if col not in fila:
                raise SystemExit(f"{ruta}: falta la columna '{col}'")
    return filas


def leer_oraciones():
    """id → (chino, pinyin, inglés) de cmn_sen_db_2.tsv."""
    datos = {}
    with open(ORACIONES, encoding="utf-8") as f:
        for linea in f:
            partes = linea.rstrip("\n").split("\t")
            if len(partes) >= 5:
                datos[partes[0]] = (partes[1].strip(), partes[3].strip(), partes[4].strip())
    return datos


# ═════════════════════════════════════════════════════════════════════════════
# 2. DECISIONES POR CARÁCTER
# ═════════════════════════════════════════════════════════════════════════════

def limpiar_acepciones(acepciones):
    """Quita acepciones que no sirven (variantes, clasificadores, notas)."""
    buenas = []
    for a in acepciones:
        a = a.strip()
        if not a or NO_SIRVE.match(a):
            continue
        a = re.sub(r"\s*\(Tw\)|\s*\(Taiwan pr\.[^)]*\)", "", a).strip()
        if a and a not in buenas:
            buenas.append(a)
    return buenas


# Casos donde la regla general deja como principal una partícula en tono
# neutro, pero el carácter se cita (y se busca en el diccionario) por su
# lectura con significado propio: 地 "dì" (tierra), no la partícula "de".
PRINCIPAL_PREFERIDA = {"地": "di4"}


def lecturas_oficiales(c, lecturas_hsk, en_palabras, cedict):
    """
    Lecturas del carácter según la lista oficial HSK (con números), la
    principal primero:
      1. si el carácter es palabra por sí solo, sus lecturas (nivel más bajo
         primero); así las partículas quedan en tono neutro (吗 ma, 吧 ba);
      2. después, cómo se lee en las palabras HSK que lo contienen, primero
         las de nivel más bajo y luego las más frecuentes (觉: 觉得 jué).
    Una sílaba en tono neutro que viene de una palabra (清楚 qīngchu) se
    cambia por la misma sílaba con su tono propio (chǔ), que es como se cita
    el carácter suelto. El tono propio se busca en CC-CEDICT; si no existe
    (钥匙 yàoshi: 匙 solo se lee "shi" en esa palabra), se deja neutro.
    """
    solas = list(lecturas_hsk.get(c, []))
    de_palabras = sorted(en_palabras.get(c, {}).items(), key=lambda kv: (kv[1][0], -kv[1][1]))
    # Las lecturas en tono neutro dentro de palabras van después de las que
    # tienen tono propio (卜: 萝卜 luóbo es de nivel más bajo, pero se cita bǔ).
    de_palabras.sort(key=lambda kv: kv[0].endswith("5"))
    candidatas = solas + [s for s, _ in de_palabras if s not in solas]
    if not candidatas:
        return []

    def sin_num(x):
        return re.sub(r"\d", "", x)

    tonos_cedict = [normalizar_num(e[1]) for e in cedict.get(c, []) if not e[1][:1].isupper()]
    resultado = []
    for x in candidatas:
        if x.endswith("5") and x not in solas:
            misma = [y for y in candidatas + tonos_cedict if sin_num(y) == sin_num(x) and not y.endswith("5")]
            if misma:
                x = misma[0]
        if x not in resultado:
            resultado.append(x)
    preferida = PRINCIPAL_PREFERIDA.get(c)
    if preferida in resultado:
        resultado.remove(preferida)
        resultado.insert(0, preferida)
    # "Otras lecturas": todas las demás que aparecen en la lista oficial, también
    # las que solo cambian de tono (好 hǎo / hào, 教 jiāo / jiào, 为 wéi / wèi).
    return resultado


def elegir_lectura(c, lecturas_hsk, mmh, cedict):
    """
    Lectura principal del carácter (con números), en este orden de confianza:
      1. la que da la lista oficial HSK (ver lecturas_oficiales);
      2. la más usual según Unihan (primer pinyin de make-me-a-hanzi);
      3. la mejor entrada de CC-CEDICT (minúscula, no variante).
    """
    if lecturas_hsk.get(c):
        return lecturas_hsk[c][0]
    pys = mmh.get(c, {}).get("pinyin") or []
    if pys:
        return acentos_a_num(pys[0])
    candidatos = sorted(
        cedict.get(c, []),
        key=lambda e: (e[1][:1].isupper(), not limpiar_acepciones(e[2]), e[0]))
    if candidatos:
        return normalizar_num(candidatos[0][1])
    return ""


def significado_ingles(c, lectura, mmh, cedict):
    """Acepciones de CC-CEDICT para esa lectura; si no hay, las de Unihan."""
    entradas = cedict.get(c, [])
    iguales = [e for e in entradas if normalizar_num(e[1]) == lectura]
    # Primero las entradas en minúscula (las mayúsculas son apellidos/nombres).
    iguales.sort(key=lambda e: (e[1][:1].isupper(), e[0]))
    acepciones = []
    for _orden, _py, acs in iguales:
        for a in limpiar_acepciones(acs):
            if a not in acepciones:
                acepciones.append(a)
    if not acepciones:
        for _orden, _py, acs in sorted(entradas, key=lambda e: (e[1][:1].isupper(), e[0])):
            acepciones = limpiar_acepciones(acs)
            if acepciones:
                break
    if not acepciones and mmh.get(c, {}).get("definition"):
        acepciones = [mmh[c]["definition"]]
    return "; ".join(acepciones[:MAX_ACEPCIONES_EN])


def significado_por_lecturas(c, lectura, lecturas_hsk, mmh, cedict):
    """
    Si el carácter tiene varias lecturas oficiales (地: de / dì), etiqueta los
    significados de cada una: "de: …  |  dì: …". Si tiene una sola, devuelve
    los significados de esa lectura.
    """
    todas = lecturas_hsk.get(c, [])
    if len(todas) < 2:
        return significado_ingles(c, lectura, mmh, cedict)
    partes = []
    for r in todas:
        sig = significado_ingles(c, r, mmh, cedict)
        if sig:
            partes.append(f"{num_a_acentos(r)}: {sig}")
    return "  |  ".join(partes)


# ═════════════════════════════════════════════════════════════════════════════
# 3. ESQUEMA
# ═════════════════════════════════════════════════════════════════════════════

ESQUEMA = """
-- Datos generales de esta versión del contenido.
CREATE TABLE meta (
    clave TEXT PRIMARY KEY,
    valor TEXT NOT NULL
);

-- Los 214 radicales Kangxi.
CREATE TABLE radicales (
    numero          INTEGER PRIMARY KEY,   -- 1 a 214
    forma_principal TEXT    NOT NULL,      -- la que se muestra (水)
    variantes       TEXT    NOT NULL,      -- otras formas, separadas por espacio (氵 氺)
    nombre_es       TEXT    NOT NULL,      -- "agua"
    nombre_en       TEXT    NOT NULL,      -- "water" (interfaz en inglés)
    pinyin          TEXT    NOT NULL,      -- con acentos
    trazos          INTEGER NOT NULL,      -- trazos del radical
    caracter_id     INTEGER,               -- id en `caracteres` para practicarlo (NULL si no hay trazos)
    total_hsk       INTEGER NOT NULL,      -- caracteres HSK de su familia
    total           INTEGER NOT NULL       -- todos los caracteres de su familia
);

-- Un renglón por carácter con datos de trazo.
CREATE TABLE caracteres (
    id               INTEGER PRIMARY KEY,
    caracter         TEXT    NOT NULL UNIQUE,
    pinyin           TEXT    NOT NULL,     -- con acentos: "hǎo"
    pinyin_num       TEXT    NOT NULL,     -- con número:  "hao3" (color por tono)
    pinyin_plano     TEXT    NOT NULL,     -- sin tono:    "hao"  (búsqueda)
    otras_lecturas   TEXT    NOT NULL,     -- otras lecturas oficiales HSK, con acentos ("dì"), separadas por espacio
    significado_es   TEXT,                 -- NULL si aún no hay traducción
    significado_en   TEXT    NOT NULL,
    nivel_hsk        INTEGER NOT NULL,     -- 1-6; 7 = niveles 7-9; 0 = fuera de HSK
    nivel_escritura  INTEGER,              -- 1, 2 o 3 si está en la lista oficial de escritura a mano
    radical          INTEGER NOT NULL,     -- número Kangxi (1-214)
    trazos_extra     INTEGER NOT NULL,     -- trazos además del radical
    num_trazos       INTEGER NOT NULL,     -- trazos totales
    es_forma_radical INTEGER NOT NULL,     -- 1 si el carácter ES un radical o una de sus variantes
    frecuencia       INTEGER NOT NULL,     -- cuántas palabras HSK lo usan (orden de estudio)
    orden_oficial    INTEGER NOT NULL,     -- posición en la lista oficial HSK (9999 si no es HSK)
    trazos_svg       TEXT    NOT NULL,     -- JSON: lista de contornos SVG (sistema de 1024×1024)
    medianas         TEXT    NOT NULL      -- JSON: lista de trazos; cada uno, lista de puntos [x, y]
);
CREATE INDEX idx_caracteres_nivel   ON caracteres (nivel_hsk, frecuencia DESC);
CREATE INDEX idx_caracteres_radical ON caracteres (radical, nivel_hsk);

-- Oraciones de ejemplo para cada carácter.
CREATE TABLE ejemplos (
    id          INTEGER PRIMARY KEY,
    caracter_id INTEGER NOT NULL REFERENCES caracteres (id),
    orden       INTEGER NOT NULL,
    chino       TEXT    NOT NULL,
    pinyin      TEXT    NOT NULL,
    espanol     TEXT,
    ingles      TEXT
);
CREATE INDEX idx_ejemplos_caracter ON ejemplos (caracter_id, orden);

-- Sección «Leer»: libros graduados por nivel HSK (ver libros.py).
CREATE TABLE libros (
    id            INTEGER PRIMARY KEY,
    clave         TEXT    NOT NULL UNIQUE,  -- "cuentos-para-ninos" (el progreso de lectura usa esta clave)
    titulo        TEXT    NOT NULL,
    titulo_pinyin TEXT    NOT NULL,         -- sílabas separadas por espacio
    titulo_es     TEXT    NOT NULL,
    nivel_hsk     INTEGER NOT NULL,         -- 1-6; 7 = niveles 7-9
    tipo          TEXT    NOT NULL,         -- adaptado | original | tema (HSK 7-9 por temas, ver temas.py)
    descripcion   TEXT    NOT NULL,
    fuente        TEXT    NOT NULL,         -- de dónde viene y su licencia
    cobertura     REAL    NOT NULL,         -- fracción de caracteres que conoce alguien de ese nivel
    caracteres    INTEGER NOT NULL,         -- caracteres chinos en total
    -- Solo los temas (NULL en los libros):
    grupo          INTEGER,                 -- 1-5: los cinco grupos de temas del temario
    caracter       TEXT,                    -- el que lo representa en el camino
    titulo_en      TEXT,
    descripcion_en TEXT
);

CREATE TABLE capitulos (
    id            INTEGER PRIMARY KEY,
    libro_id      INTEGER NOT NULL REFERENCES libros (id),
    orden         INTEGER NOT NULL,         -- 1, 2, 3…
    titulo        TEXT    NOT NULL,
    titulo_pinyin TEXT    NOT NULL,
    titulo_es     TEXT    NOT NULL,
    origen        TEXT    NOT NULL,         -- de qué obra o época viene la historia
    palabras      TEXT    NOT NULL,         -- JSON: [{"chino", "pinyin", "espanol"}] vocabulario del capítulo ("ingles", en los temas)
    titulo_en     TEXT                      -- solo los temas
);
CREATE INDEX idx_capitulos_libro ON capitulos (libro_id, orden);

CREATE TABLE parrafos (
    id            INTEGER PRIMARY KEY,
    capitulo_id   INTEGER NOT NULL REFERENCES capitulos (id),
    orden         INTEGER NOT NULL,
    chino         TEXT    NOT NULL,
    pinyin        TEXT    NOT NULL,         -- JSON: una sílaba por carácter de `chino` ("" si no es chino)
    nombres       TEXT    NOT NULL,         -- JSON: [[inicio, fin], …] nombres propios (se subrayan)
    espanol       TEXT    NOT NULL,
    ingles        TEXT                      -- solo los temas
);
CREATE INDEX idx_parrafos_capitulo ON parrafos (capitulo_id, orden);

-- Preguntas de comprensión al final de cada capítulo (libros/preguntas.json).
-- Las opciones van barajadas de forma fija: la misma pregunta siempre
-- muestra el mismo orden, y la respuesta correcta no cae siempre en el mismo
-- lugar.
CREATE TABLE preguntas (
    id            INTEGER PRIMARY KEY,
    capitulo_id   INTEGER NOT NULL REFERENCES capitulos (id),
    orden         INTEGER NOT NULL,
    pregunta_es   TEXT    NOT NULL,
    pregunta_en   TEXT    NOT NULL,
    opciones_es   TEXT    NOT NULL,         -- JSON: cuatro opciones
    opciones_en   TEXT    NOT NULL,         -- JSON: las mismas, en el mismo orden
    correcta      INTEGER NOT NULL          -- posición (0-3) de la opción correcta
);
CREATE INDEX idx_preguntas_capitulo ON preguntas (capitulo_id, orden);

-- Tradicional → simplificado, carácter por carácter (OpenCC). Sirve para
-- consultar los caracteres de libros propios escritos en tradicional.
CREATE TABLE tradicional (
    trad  TEXT PRIMARY KEY,
    simp  TEXT NOT NULL
);

-- Tablas para decodificar texto. "gbk": un carácter por cada par de bytes
-- (primer byte 0x81-0xFE, segundo 0x40-0xFE): posición (b1-0x81)*191 + (b2-0x40).
-- U+FFFD donde no hay carácter. Así la app lee archivos TXT chinos en GBK.
CREATE TABLE decodificacion (
    nombre TEXT PRIMARY KEY,
    tabla  TEXT NOT NULL
);

-- Vocabulario HSK 3.0 (las ~11,000 palabras de la lista oficial, más las que
-- agrega el temario de 2025). De aquí
-- salen el repaso de palabras, la escucha y el ejercicio de pinyin.
CREATE TABLE palabras (
    id             INTEGER PRIMARY KEY,
    palabra        TEXT    NOT NULL UNIQUE,  -- simplificado y sin notas: 有些, 爸爸
    forma          TEXT    NOT NULL,         -- como viene en la lista: 有（一）些, 爸爸|爸
    pinyin         TEXT    NOT NULL,         -- con acentos, como en la lista: "bàba"
    pinyin_num     TEXT    NOT NULL,         -- una sílaba por carácter: "ba4 ba5" ("_" = 儿 de erhua)
    clase          TEXT    NOT NULL,         -- categoría gramatical (N, V, Adj…) o ''
    nivel_hsk      INTEGER NOT NULL,         -- 1-6; 7 = niveles 7-9
    significado_es TEXT,                     -- NULL si aún no hay traducción
    significado_en TEXT    NOT NULL,
    audio          INTEGER NOT NULL,         -- 1 si hay grabación en assets/audio/palabras
    orden          INTEGER NOT NULL,         -- posición en la lista oficial
    nivel_examen   INTEGER,                  -- nivel en el temario de 2025 (7 = 7-9); NULL si ya no viene
    breve_es       TEXT,                     -- glosa corta para el camino; NULL si no la hay
    breve_en       TEXT
);
CREATE INDEX idx_palabras_nivel ON palabras (nivel_hsk, orden);

-- Frases esenciales: lo que hay que saber decir sí o sí (Practicar → Frases
-- esenciales; fuentes/frases/frases_esenciales.tsv).
CREATE TABLE frases (
    id         INTEGER PRIMARY KEY,      -- el del archivo; es fijo (el progreso del usuario lo usa)
    situacion  TEXT    NOT NULL,         -- saludos, cortesia… (SITUACIONES)
    orden      INTEGER NOT NULL,         -- posición dentro de su situación: 1, 2, 3…
    chino      TEXT    NOT NULL,
    pinyin     TEXT    NOT NULL,         -- por palabras, como se muestra: "zhège duōshao qián?"
    silabas    TEXT    NOT NULL,         -- JSON: una sílaba por carácter de `chino` ("" si no es chino; "r" = 儿 de erhua)
    palabras   TEXT    NOT NULL,         -- JSON: [{"chino", "pinyin"}] las palabras de la frase, en orden
    espanol    TEXT    NOT NULL,
    ingles     TEXT    NOT NULL,
    nota       TEXT,                     -- cuándo se usa o qué se puede cambiar; NULL si no hay
    nivel_hsk  INTEGER NOT NULL          -- el nivel más alto de sus caracteres
);
CREATE INDEX idx_frases_situacion ON frases (situacion, orden);

-- «El camino»: el curso por unidades (fuentes/camino/, ver camino.py).
CREATE TABLE unidades (
    id         INTEGER PRIMARY KEY,      -- nivel × 100 + número: 101 … 125; es fijo (el progreso lo usa)
    nivel      INTEGER NOT NULL,
    numero     INTEGER NOT NULL,         -- 1, 2, 3… dentro de su nivel
    caracter   TEXT    NOT NULL,         -- el que se ve en su flor
    titulo_es  TEXT    NOT NULL,
    titulo_en  TEXT    NOT NULL,
    meta_es    TEXT    NOT NULL,         -- lo que se puede hacer al terminarla
    meta_en    TEXT    NOT NULL,
    dialogo_es TEXT    NOT NULL,         -- título del diálogo
    dialogo_en TEXT    NOT NULL,
    lectura_es TEXT,                     -- título de su lectura; NULL si no trae (HSK 1)
    lectura_en TEXT,
    parrafo_es TEXT,                     -- sobre qué escribir; NULL si no trae (antes de HSK 4)
    parrafo_en TEXT,
    parrafo_palabras TEXT                -- las que conviene usar, separadas por espacio
);

CREATE TABLE unidad_palabras (
    unidad_id  INTEGER NOT NULL REFERENCES unidades (id),
    orden      INTEGER NOT NULL,
    palabra_id INTEGER NOT NULL REFERENCES palabras (id),
    PRIMARY KEY (unidad_id, orden)
);

-- Los que se escriben a mano en cada unidad (de la lista de escritura del temario).
CREATE TABLE unidad_caracteres (
    unidad_id   INTEGER NOT NULL REFERENCES unidades (id),
    orden       INTEGER NOT NULL,
    caracter_id INTEGER NOT NULL REFERENCES caracteres (id),
    PRIMARY KEY (unidad_id, orden)
);

CREATE TABLE gramatica (
    id             INTEGER PRIMARY KEY,
    unidad_id      INTEGER NOT NULL REFERENCES unidades (id),
    orden          INTEGER NOT NULL,
    puntos         TEXT    NOT NULL,     -- números del temario que cubre, separados por espacio
    estructura_es  TEXT    NOT NULL,     -- "número + 个 + persona o cosa"
    estructura_en  TEXT    NOT NULL,
    titulo_es      TEXT    NOT NULL,
    titulo_en      TEXT    NOT NULL,
    explicacion_es TEXT    NOT NULL,
    explicacion_en TEXT    NOT NULL
);
CREATE INDEX idx_gramatica_unidad ON gramatica (unidad_id, orden);

-- Ejemplos de la gramática (gramatica_id), líneas del diálogo (gramatica_id
-- NULL) y oraciones de la lectura (gramatica_id NULL y lectura 1).
CREATE TABLE oraciones (
    id           INTEGER PRIMARY KEY,
    unidad_id    INTEGER NOT NULL REFERENCES unidades (id),
    gramatica_id INTEGER REFERENCES gramatica (id),
    lectura      INTEGER NOT NULL,
    orden        INTEGER NOT NULL,
    quien        TEXT    NOT NULL,       -- quién habla en el diálogo; '' en los ejemplos
    quien_pinyin TEXT    NOT NULL,
    chino        TEXT    NOT NULL,
    pinyin       TEXT    NOT NULL,       -- por palabras, como en `frases`
    silabas      TEXT    NOT NULL,       -- JSON, como en `frases`
    palabras     TEXT    NOT NULL,       -- JSON, como en `frases`
    espanol      TEXT    NOT NULL,
    ingles       TEXT    NOT NULL
);
CREATE INDEX idx_oraciones_unidad ON oraciones (unidad_id, gramatica_id, orden);

-- Lo que se pregunta de cada lectura.
CREATE TABLE preguntas_lectura (
    id          INTEGER PRIMARY KEY,
    unidad_id   INTEGER NOT NULL REFERENCES unidades (id),
    orden       INTEGER NOT NULL,
    pregunta_es TEXT    NOT NULL,
    pregunta_en TEXT    NOT NULL,
    opciones_es TEXT    NOT NULL,        -- JSON: tres; la primera es la correcta (la app las revuelve)
    opciones_en TEXT    NOT NULL
);
CREATE INDEX idx_preguntas_lectura ON preguntas_lectura (unidad_id, orden);

-- Guiones para practicar con otra persona (fuentes/camino/guiones.txt).
CREATE TABLE guiones (
    id        INTEGER PRIMARY KEY,
    nivel     INTEGER NOT NULL,
    orden     INTEGER NOT NULL,
    caracter  TEXT    NOT NULL,
    titulo_es TEXT    NOT NULL,
    titulo_en TEXT    NOT NULL,
    escena_es TEXT    NOT NULL,
    escena_en TEXT    NOT NULL,
    papeles   TEXT    NOT NULL           -- JSON: dos {"quien_es", "quien_en", "metas_es": [], "metas_en": []}
);
CREATE TABLE guion_frases (
    id       INTEGER PRIMARY KEY,
    guion_id INTEGER NOT NULL REFERENCES guiones (id),
    papel    INTEGER NOT NULL,           -- 0 o 1
    orden    INTEGER NOT NULL,
    chino    TEXT    NOT NULL,
    pinyin   TEXT    NOT NULL,
    silabas  TEXT    NOT NULL,           -- JSON, como en `frases`
    palabras TEXT    NOT NULL,           -- JSON, como en `frases`
    espanol  TEXT    NOT NULL,
    ingles   TEXT    NOT NULL
);
CREATE INDEX idx_guion_frases ON guion_frases (guion_id, papel, orden);

-- La curva del tono de las palabras grabadas de una o dos sílabas
-- (fuentes/curvas_tono.tsv): 20 puntos, un byte cada uno (décimas de semitono
-- + 128). Ver lib/helpers/tono_voz.dart.
CREATE TABLE curvas (
    palabra_id INTEGER PRIMARY KEY REFERENCES palabras (id),
    puntos     BLOB NOT NULL
);
"""


def filas_de_curvas(palabras):
    """La curva de cada palabra que la tiene; su grabación se llama como sus caracteres en hexadecimal."""
    por_grabacion = {"palabras/" + "-".join(f"{ord(c):x}" for c in f["palabra"]): f["id"]
                     for f in palabras if f["audio"]}
    filas = []
    with open(CURVAS, encoding="utf-8") as f:
        for linea in f:
            if linea.startswith("#") or not linea.strip():
                continue
            grabacion, puntos = linea.rstrip("\n").split("\t")
            if grabacion in por_grabacion:
                filas.append({"palabra_id": por_grabacion[grabacion], "puntos": bytes.fromhex(puntos)})
    return filas


def leer_tradicional():
    """Pares (tradicional, simplificado) de un solo carácter, de OpenCC."""
    pares = []
    with open(OPENCC_TS, encoding="utf-8") as f:
        for linea in f:
            if linea.startswith("#") or "\t" not in linea:
                continue
            trad, simps = linea.rstrip("\n").split("\t", 1)
            simp = simps.split(" ")[0]
            if len(trad) == 1 and len(simp) == 1 and trad != simp:
                pares.append({"trad": trad, "simp": simp})
    return pares


def tabla_gbk():
    """Tabla de 126 × 191 caracteres para los pares de bytes de GBK/GB18030."""
    tabla = []
    for b1 in range(0x81, 0xFF):
        for b2 in range(0x40, 0xFF):
            c = "\ufffd"
            if b2 != 0x7F:
                try:
                    d = bytes([b1, b2]).decode("gb18030")
                    if len(d) == 1 and ord(d) <= 0xFFFF:
                        c = d
                except UnicodeDecodeError:
                    pass
            tabla.append(c)
    return "".join(tabla)


def filas_de_libros(nivel_de):
    """Libros, capítulos y párrafos listos para insertar."""
    import libros as L
    generado = {}
    if os.path.exists(L.GENERADO):
        with open(L.GENERADO, encoding="utf-8") as f:
            generado = json.load(f)
    libros, capitulos, parrafos = [], [], []
    for lid, libro in enumerate(L.todos_los_libros(), 1):
        g = generado.get(libro["clave"])
        if g is None or g["huella"] != libro["huella"]:
            sys.exit(f"El libro {libro['archivo']} cambió: corre antes "
                     "python herramientas_datos/preparar_libros.py")
        fraccion, _ = L.cobertura(libro, nivel_de)
        total = sum(1 for _ in L.caracteres_contables(libro))
        libros.append({
            "id": lid, "clave": libro["clave"], "titulo": libro["titulo"],
            "titulo_pinyin": " ".join(x for x in g["titulo"] if x),
            "titulo_es": libro["titulo_es"], "nivel_hsk": libro["nivel"], "tipo": libro["tipo"],
            "descripcion": libro["descripcion"], "fuente": libro["fuente"],
            "cobertura": round(fraccion, 4), "caracteres": total,
        })
        for orden, (cap, gc) in enumerate(zip(libro["capitulos"], g["capitulos"]), 1):
            cid = len(capitulos) + 1
            capitulos.append({
                "id": cid, "libro_id": lid, "orden": orden, "titulo": cap["titulo"],
                "titulo_pinyin": " ".join(x for x in gc["titulo"] if x),
                "titulo_es": cap["titulo_es"], "origen": cap["origen"],
                "palabras": json.dumps([
                    {"chino": p["chino"], "pinyin": " ".join(x for x in py if x), "espanol": p["espanol"]}
                    for p, py in zip(cap["palabras"], gc["palabras"])
                ], ensure_ascii=False),
            })
            for po, (par, py) in enumerate(zip(cap["parrafos"], gc["parrafos"]), 1):
                parrafos.append({
                    "id": len(parrafos) + 1, "capitulo_id": cid, "orden": po,
                    "chino": par["chino"], "pinyin": json.dumps(py, ensure_ascii=False),
                    "nombres": json.dumps(par["nombres"]), "espanol": par["espanol"],
                })
    return libros, capitulos, parrafos


def filas_de_preguntas(libros, capitulos):
    """Preguntas de comprensión con las opciones barajadas de forma fija."""
    import random
    ruta = os.path.join(FUENTES, "libros", "preguntas.json")
    if not os.path.exists(ruta):
        return []
    with open(ruta, encoding="utf-8") as f:
        datos = json.load(f)
    clave_de = {l["id"]: l["clave"] for l in libros}
    capitulo_de = {(clave_de[c["libro_id"]], c["orden"]): c["id"] for c in capitulos}
    filas = []
    for clave, por_capitulo in datos.items():
        if clave.startswith("_"):
            continue
        for cap, preguntas in por_capitulo.items():
            cid = capitulo_de.get((clave, int(cap)))
            if cid is None:
                sys.exit(f"preguntas.json: el libro «{clave}» no tiene capítulo {cap}")
            for k, q in enumerate(preguntas, 1):
                orden = list(range(4))
                random.Random(f"{clave}:{cap}:{k}").shuffle(orden)
                filas.append({
                    "id": len(filas) + 1, "capitulo_id": cid, "orden": k,
                    "pregunta_es": q["es"][0], "pregunta_en": q["en"][0],
                    "opciones_es": json.dumps([q["es"][1 + i] for i in orden], ensure_ascii=False),
                    "opciones_en": json.dumps([q["en"][1 + i] for i in orden], ensure_ascii=False),
                    "correcta": orden.index(q["c"]),
                })
    return filas


# ═════════════════════════════════════════════════════════════════════════════
# 4. CONSTRUCCIÓN
# ═════════════════════════════════════════════════════════════════════════════

def leer_cedict_palabras():
    """(simplificado, pinyin con número en minúsculas) → acepciones, para palabras."""
    patron = re.compile(r"^(\S+) (\S+) \[([^\]]+)\] /(.*)/\s*$")
    datos = defaultdict(list)
    with open(CEDICT, encoding="utf-8") as f:
        for linea in f:
            if linea.startswith("#"):
                continue
            m = patron.match(linea.rstrip("\n"))
            if not m:
                continue
            _trad, simp, pinyin, acepciones = m.groups()
            lista = [a.strip() for a in acepciones.split("/")]
            datos[(simp, pinyin.lower())].extend(lista)
            datos[(simp, None)].extend(lista)
    return datos


def filas_de_palabras(caracteres, validas):
    """
    Vocabulario HSK 3.0 → filas de la tabla `palabras`.

    [caracteres]: filas ya armadas de la tabla caracteres (para el
    significado de las palabras de un solo carácter).
    """
    cedict = leer_cedict_palabras()
    espanol = {f["palabra"]: f["significado_es"].strip()
               for f in leer_tsv_simple(PALABRAS_ES, ["palabra", "significado_es"])
               if f["significado_es"].strip()}
    por_caracter = {f["caracter"]: f for f in caracteres}
    con_audio = set()
    if os.path.exists(LISTA_AUDIO_PALABRAS):
        with open(LISTA_AUDIO_PALABRAS, encoding="utf-8") as f:
            con_audio = {l.strip() for l in f if l.strip()}

    with open(HSK_PALABRAS, encoding="utf-8") as f:
        filas_hsk = list(csv.DictReader(f))

    def nivel(fila):
        return 7 if fila["Level"] == "7-9" else int(fila["Level"])

    filas_hsk.sort(key=lambda fila: (nivel(fila), fila["ID"]))
    salida, indice, problemas = [], {}, []
    for fila in filas_hsk:
        forma = fila["Simplified"]
        original = forma.split("|")[0]
        palabra = re.sub(r"[（(].*?[)）]|\d|…", "", original).strip()
        if not palabra or not all("\u3400" <= ch <= "\u9fff" for ch in palabra):
            continue
        py = fila["Pinyin"].split("|")[0]
        py = re.sub(r"[（(].*?[)）]|…", "", py)
        py = re.split(r"/", py)[0].strip()

        # Una sílaba por carácter; el 儿 del erhua (一点儿 yīdiǎnr) va con "_".
        silabas = None
        if len(palabra) > 1 and palabra.endswith("儿") and py.endswith("r"):
            silabas = partir_pinyin(py[:-1], len(palabra) - 1, validas)
            if silabas:
                silabas = silabas + ["_"]
        if not silabas:
            silabas = partir_pinyin(py, len(palabra), validas)
        if not silabas:
            problemas.append(f"palabra {palabra}: no se pudo partir el pinyin {py!r}")
            continue

        # Significados: inglés de CC-CEDICT; español de la traducción propia
        # (o el del carácter, si la palabra es un solo carácter).
        claves = re.findall(r"[^|;\s]+\|([^\[;]+)\[([^\]]+)\]", fila["CEDICT"] or "")
        acepciones = []
        for simp, pin in claves:
            acepciones += cedict.get((simp, pin.lower()), [])
        if not acepciones:
            acepciones = cedict.get((palabra, None), [])
        ingles = "; ".join(limpiar_acepciones(acepciones)[:4])
        car = por_caracter.get(palabra) if len(palabra) == 1 else None
        if not ingles and car:
            ingles = car["significado_en"]
        es = espanol.get(original) or espanol.get(palabra)
        if not es and car:
            es = car["significado_es"]

        if palabra in indice:
            # Misma palabra dos veces (面1 cara / 面2 fideos): se juntan los significados.
            previa = salida[indice[palabra]]
            if es and previa["significado_es"] and es not in previa["significado_es"]:
                previa["significado_es"] += "; " + es
            continue
        indice[palabra] = len(salida)
        salida.append({
            "id": len(salida) + 1,
            "palabra": palabra,
            "forma": forma,
            "pinyin": py,
            "pinyin_num": " ".join(silabas),
            "clase": fila["POS"] or "",
            "nivel_hsk": nivel(fila),
            "significado_es": es or None,
            "significado_en": ingles or "",
            "audio": 1 if palabra in con_audio else 0,
            "orden": len(salida) + 1,
            "nivel_examen": None, "breve_es": None, "breve_en": None,
        })

    # Temario de 2025: glosas cortas para el camino y las palabras que no
    # estaban en la lista de 2021 (这个, 你好…), que van al final.
    for nivel_examen in (*camino.NIVELES, temas.NIVEL):
        for fila in leer_tsv_simple(camino.ruta_palabras(nivel_examen), ["palabra", "es", "en", "pinyin"]):
            palabra, py = fila["palabra"].strip(), (fila["pinyin"] or "").strip()
            if nivel_examen == temas.NIVEL and palabra in indice:
                # De HSK 7-9 solo se escriben las glosas que faltan; y lo que
                # el camino ya enseñó con el mismo texto se queda en su nivel.
                if not salida[indice[palabra]]["nivel_examen"]:
                    salida[indice[palabra]]["nivel_examen"] = nivel_examen
                continue
            silabas = partir_pinyin(py, len(palabra), validas) if py else None
            if py and not silabas:
                problemas.append(f"palabra {palabra}: no se pudo partir el pinyin {py!r}")
                continue
            if palabra not in indice:
                if not py:
                    problemas.append(f"palabra {palabra}: no está en hsk30.csv y le falta el pinyin")
                    continue
                indice[palabra] = len(salida)
                salida.append({
                    "id": len(salida) + 1, "palabra": palabra, "forma": palabra,
                    "pinyin": py, "pinyin_num": " ".join(silabas), "clase": "", "nivel_hsk": nivel_examen,
                    "significado_es": fila["es"].strip(), "significado_en": fila["en"].strip(),
                    "audio": 1 if palabra in con_audio else 0, "orden": len(salida) + 1})
            elif py:
                # El camino enseña otra lectura (只 zhī, no zhǐ): la grabación no sirve.
                salida[indice[palabra]].update(pinyin=py, pinyin_num=" ".join(silabas), audio=0)
            salida[indice[palabra]].update(
                nivel_examen=nivel_examen, breve_es=fila["es"].strip(), breve_en=fila["en"].strip())
    return salida, problemas


def repartir_pinyin(chino, pinyin, validas):
    """
    Reparte un pinyin escrito por palabras ("zhège duōshao qián?") entre los
    caracteres de [chino]. Devuelve (sílabas, palabras): una sílaba por
    carácter ("" si no es chino) para leer la frase con las grabaciones, y las
    palabras en orden, que son las fichas de los ejercicios de armar. None si
    no cuadran.
    """
    han = [i for i, c in enumerate(chino) if "㐀" <= c <= "鿿"]
    silabas, palabras = [""] * len(chino), []
    siguiente = 0                         # posición en `han` del próximo carácter sin sílaba
    for trozo in re.findall(r"[^\s,.?!;:…，。？！；：]+", pinyin):
        sils = silabas_de_pinyin(trozo, validas)
        if not sils or siguiente + len(sils) > len(han):
            return None
        posiciones = han[siguiente:siguiente + len(sils)]
        for i, s in zip(posiciones, sils):
            silabas[i] = num_a_acentos(s)
        palabras.append({"chino": "".join(chino[i] for i in posiciones), "pinyin": trozo})
        siguiente += len(sils)
    return (silabas, palabras) if siguiente == len(han) else None


def filas_de_frases(nivel_de, validas):
    """
    Frases esenciales → filas de la tabla `frases`.

    [nivel_de]: carácter → nivel HSK (0 = fuera de HSK).
    """
    columnas = ["id", "situacion", "chino", "pinyin", "espanol", "ingles", "nota"]
    salida, problemas = [], []
    orden_en = defaultdict(int)
    for fila in leer_tsv_simple(FRASES, columnas):
        id_ = fila["id"].strip()
        situacion = fila["situacion"].strip()
        chino, pinyin = fila["chino"].strip(), fila["pinyin"].strip()
        if situacion not in SITUACIONES:
            problemas.append(f"frase {id_}: situación desconocida «{situacion}»")
            continue

        partida = repartir_pinyin(chino, pinyin, validas)
        if not partida:
            problemas.append(f"frase {id_}: el pinyin «{pinyin}» no cuadra con «{chino}»")
            continue
        silabas, palabras = partida

        orden_en[situacion] += 1
        nota = (fila["nota"] or "").strip()
        salida.append({
            "id": int(id_), "situacion": situacion, "orden": orden_en[situacion],
            "chino": chino, "pinyin": pinyin,
            "silabas": json.dumps(silabas, ensure_ascii=False),
            "palabras": json.dumps(palabras, ensure_ascii=False),
            "espanol": fila["espanol"].strip(), "ingles": fila["ingles"].strip(),
            "nota": nota or None,
            "nivel_hsk": max((nivel_de.get(c, 0) for c in chino if "㐀" <= c <= "鿿"), default=0),
        })
    return salida, problemas


def construir():
    graficos = leer_graphics()
    mmh = leer_dictionary()
    cedict = leer_cedict()
    hsk = leer_hsk_caracteres()
    lecturas_hsk = leer_lecturas_hsk()
    unihan = leer_unihan()
    radicales = leer_radicales()
    # Lecturas oficiales: palabra sola + cómo se lee en las palabras HSK.
    en_palabras = leer_lecturas_en_palabras(silabas_validas(cedict))
    lecturas_hsk = {c: lecturas_oficiales(c, lecturas_hsk, en_palabras, cedict)
                    for c in set(lecturas_hsk) | set(en_palabras)}
    significados_es = {f["caracter"]: f["significado_es"].strip()
                       for f in leer_tsv_simple(SIGNIFICADOS_ES, ["caracter", "significado_es"])
                       if f["significado_es"].strip()}

    # Formas de radical: carácter → números de radical que representa.
    formas_radical = defaultdict(set)
    pinyin_de_forma = {}
    for r in radicales:
        for forma in [r["forma_principal"]] + r["variantes"].split():
            formas_radical[forma].add(int(r["numero"]))
            pinyin_de_forma.setdefault(forma, r["pinyin"])
    # Las formas del bloque "suplemento de radicales" (⺈, ⺼…) no tienen
    # lectura propia: se leen como su radical.
    for forma, numero in RADICAL_SUPLEMENTO.items():
        formas_radical[forma].add(numero)
        principal = next(r for r in radicales if int(r["numero"]) == numero)
        pinyin_de_forma.setdefault(forma, principal["pinyin"])

    # Orden de los caracteres: primero HSK (en orden oficial), luego el resto
    # por número de radical. Así los id son estables y fáciles de leer.
    def orden(c):
        if c in hsk:
            return (0, hsk[c]["orden"])
        return (1, unihan.get(c, (RADICAL_SUPLEMENTO.get(c, 999), 0)), c)

    filas, problemas = [], []
    for id_, c in enumerate(sorted(graficos, key=orden), start=1):
        trazos, medianas = graficos[c]

        lectura = elegir_lectura(c, lecturas_hsk, mmh, cedict)
        if not lectura and c in pinyin_de_forma:
            lectura = acentos_a_num(pinyin_de_forma[c])
        if not lectura:
            problemas.append(f"{c}: sin lectura (componente sin pronunciación propia)")

        if c in unihan:
            radical, extra = unihan[c]
        elif c in RADICAL_SUPLEMENTO:
            radical, extra = RADICAL_SUPLEMENTO[c], 0
        else:
            problemas.append(f"{c}: sin radical")
            radical, extra = 0, 0

        datos_hsk = hsk.get(c)
        filas.append({
            "id": id_,
            "caracter": c,
            "pinyin": num_a_acentos(lectura) if lectura else "",
            "pinyin_num": lectura,
            "pinyin_plano": sin_tono(lectura) if lectura else "",
            "significado_es": significados_es.get(c),
            "otras_lecturas": " ".join(num_a_acentos(x) for x in lecturas_hsk.get(c, [])[1:]),
            "significado_en": significado_por_lecturas(c, lectura, lecturas_hsk, mmh, cedict),
            "nivel_hsk": datos_hsk["nivel"] if datos_hsk else 0,
            "nivel_escritura": datos_hsk["nivel_escritura"] if datos_hsk else None,
            "radical": radical,
            "trazos_extra": extra,
            "num_trazos": len(trazos),
            "es_forma_radical": 1 if c in formas_radical else 0,
            "frecuencia": datos_hsk["frecuencia"] if datos_hsk else 0,
            "orden_oficial": datos_hsk["orden"] if datos_hsk else 9999,
            "trazos_svg": json.dumps(trazos, ensure_ascii=False, separators=(",", ":")),
            "medianas": json.dumps(medianas, separators=(",", ":")),
        })

    id_por_caracter = {f["caracter"]: f["id"] for f in filas}

    # Familias de radicales.
    total, total_hsk = defaultdict(int), defaultdict(int)
    for f in filas:
        total[f["radical"]] += 1
        if f["nivel_hsk"] > 0:
            total_hsk[f["radical"]] += 1

    filas_radicales = []
    for r in radicales:
        n = int(r["numero"])
        formas = [r["forma_principal"]] + r["variantes"].split()
        practica = next((id_por_caracter[x] for x in formas if x in id_por_caracter), None)
        if practica is None:
            problemas.append(f"radical {n}: ninguna forma tiene datos de trazo")
        filas_radicales.append({
            "numero": n, "forma_principal": r["forma_principal"], "variantes": r["variantes"],
            "nombre_es": r["nombre_es"], "nombre_en": r["nombre_en"],
            "pinyin": r["pinyin"], "trazos": int(r["trazos"]),
            "caracter_id": practica, "total_hsk": total_hsk[n], "total": total[n],
        })

    # Ejemplos (si ya existen la selección y las traducciones).
    filas_ejemplos = []
    seleccion = leer_tsv_simple(EJEMPLOS_SELECCION, ["caracter", "orden", "id_oracion"])
    if seleccion:
        oraciones = leer_oraciones()
        traducciones = {f["id_oracion"]: f["espanol"].strip()
                        for f in leer_tsv_simple(EJEMPLOS_ES, ["id_oracion", "espanol"])}
        # Pinyin regenerado (oficial HSK + pypinyin); el del corpus solo de respaldo.
        pinyin_nuevo = {f["id_oracion"]: f["pinyin"].strip()
                        for f in leer_tsv_simple(EJEMPLOS_PINYIN, ["id_oracion", "pinyin"])}
        for s in seleccion:
            c, id_or = s["caracter"], s["id_oracion"]
            if c not in id_por_caracter or id_or not in oraciones:
                problemas.append(f"ejemplo {id_or} para {c}: no encontrado")
                continue
            chino, pinyin, ingles = oraciones[id_or]
            pinyin = pinyin_nuevo.get(id_or) or pinyin
            filas_ejemplos.append({
                "caracter_id": id_por_caracter[c], "orden": int(s["orden"]),
                "chino": chino, "pinyin": pinyin,
                "espanol": traducciones.get(id_or) or None, "ingles": ingles or None,
            })

    # ── Escribir la base ───────────────────────────────────────────────────
    os.makedirs(os.path.dirname(SALIDA_DB), exist_ok=True)
    temporal = SALIDA_DB + ".tmp"
    if os.path.exists(temporal):
        os.remove(temporal)
    con = sqlite3.connect(temporal)
    con.executescript(ESQUEMA)

    def insertar(tabla, registros):
        if not registros:
            return
        columnas = list(registros[0])
        con.executemany(
            f"INSERT INTO {tabla} ({', '.join(columnas)}) VALUES ({', '.join('?' * len(columnas))})",
            [tuple(r[k] for k in columnas) for r in registros])

    insertar("caracteres", filas)
    insertar("radicales", filas_radicales)
    insertar("ejemplos", filas_ejemplos)
    filas_libros, filas_capitulos, filas_parrafos = filas_de_libros(
        {f["caracter"]: f["nivel_hsk"] for f in filas})
    insertar("libros", filas_libros)
    insertar("capitulos", filas_capitulos)
    insertar("parrafos", filas_parrafos)
    filas_preguntas = filas_de_preguntas(filas_libros, filas_capitulos)
    insertar("preguntas", filas_preguntas)
    # (Los temas van más abajo: necesitan las palabras.)
    filas_trad = leer_tradicional()
    insertar("tradicional", filas_trad)
    # Para partir el pinyin de las palabras solo valen sílabas reales: CC-CEDICT
    # tiene algunas entradas de un carácter con dos sílabas pegadas (兛 "qianke").
    reales = {re.sub(r"[\d_]", "", s) for s in open(LISTA_SILABAS, encoding="utf-8").read().split()}
    validas_palabras = {s for s in silabas_validas(cedict) if s in reales} | {"r", "er", "n", "ng", "m"}
    filas_palabras, problemas_palabras = filas_de_palabras(filas, validas_palabras)
    problemas += problemas_palabras
    insertar("palabras", filas_palabras)
    lector = temas.Lector(
        filas_palabras, filas, leer_cedict_palabras(), temas.leer_temas()[1],
        lambda py: [num_a_acentos(s) for s in silabas_de_pinyin(py, validas_palabras) or []])
    tablas_temas, problemas_temas = temas.filas_de_temas(
        lector, *(len(f) + 1 for f in (filas_libros, filas_capitulos, filas_parrafos, filas_preguntas)))
    problemas += problemas_temas
    for tabla, registros in tablas_temas.items():
        insertar(tabla, registros)
    filas_frases, problemas_frases = filas_de_frases(
        {f["caracter"]: f["nivel_hsk"] for f in filas}, validas_palabras)
    problemas += problemas_frases
    insertar("frases", filas_frases)
    tablas_camino, problemas_camino = camino.filas_del_camino(
        {f["palabra"]: f["id"] for f in filas_palabras}, {f["caracter"]: f["id"] for f in filas},
        lambda chino, pinyin: repartir_pinyin(chino, pinyin, validas_palabras), leer_tsv_simple)
    problemas += problemas_camino
    for tabla, registros in tablas_camino.items():
        insertar(tabla, registros)
    filas_curvas = filas_de_curvas(filas_palabras)
    insertar("curvas", filas_curvas)
    insertar("decodificacion", [{"nombre": "gbk", "tabla": tabla_gbk()}])

    # Versión = huella del contenido: si cambia cualquier dato, cambia la
    # versión y la app sabe que debe copiar la base nueva.
    huella = hashlib.sha1()
    for tabla, orden_sql in (("caracteres", "id"), ("radicales", "numero"), ("ejemplos", "id"),
                             ("libros", "id"), ("capitulos", "id"), ("parrafos", "id"),
                             ("preguntas", "id"),
                             ("tradicional", "trad"), ("decodificacion", "nombre"),
                             ("palabras", "id"), ("frases", "id"),
                             ("unidades", "id"), ("unidad_palabras", "unidad_id, orden"),
                             ("unidad_caracteres", "unidad_id, orden"),
                             ("gramatica", "id"), ("oraciones", "id"), ("preguntas_lectura", "id"),
                             ("guiones", "id"), ("guion_frases", "id"),
                             ("curvas", "palabra_id")):
        for fila in con.execute(f"SELECT * FROM {tabla} ORDER BY {orden_sql}"):
            huella.update(repr(fila).encode("utf-8"))
    version = huella.hexdigest()[:12]
    insertar("meta", [
        {"clave": "version", "valor": version},
        {"clave": "fuentes", "valor": "make-me-a-hanzi, CC-CEDICT, HSK 3.0 (GF 0025-2021), Unihan 12.1, ofou/hsk"},
    ])
    con.commit()
    con.execute("VACUUM")
    con.close()
    os.replace(temporal, SALIDA_DB)

    os.makedirs(os.path.dirname(SALIDA_VERSION), exist_ok=True)
    with open(SALIDA_VERSION, "w", encoding="utf-8") as f:
        f.write(
            "// ARCHIVO GENERADO por herramientas_datos/construir_db.py — no editar a mano.\n"
            "//\n"
            "// Huella del contenido de assets/db/contenido.db. Cuando cambia, la app\n"
            "// reemplaza la copia local de la base de contenido (el progreso del\n"
            "// usuario vive en otra base y no se toca).\n"
            f"const String kVersionContenido = '{version}';\n")

    # ── Resumen ────────────────────────────────────────────────────────────
    por_nivel = defaultdict(int)
    for f in filas:
        por_nivel[f["nivel_hsk"]] += 1
    tam = os.path.getsize(SALIDA_DB) / 1e6
    print(f"contenido.db  versión {version}  ({tam:.1f} MB)")
    print(f"  caracteres: {len(filas)}  | por nivel: " +
          ", ".join(f"{('fuera' if k == 0 else ('7-9' if k == 7 else k))}={v}"
                    for k, v in sorted(por_nivel.items())))
    hsk_es = sum(1 for f in filas if f["nivel_hsk"] > 0 and f["significado_es"])
    print(f"  significados en español (HSK): {hsk_es} de {len(hsk)}")
    print(f"  radicales: {len(filas_radicales)}  | ejemplos: {len(filas_ejemplos)}")
    print(f"  libros: {len(filas_libros)}  | capítulos: {len(filas_capitulos)}  | párrafos: {len(filas_parrafos)}"
          f"  | preguntas: {len(filas_preguntas)}")
    print(f"  temas de HSK 7-9: {len(tablas_temas['libros'])}  | textos: {len(tablas_temas['capitulos'])}")
    print(f"  tradicional → simplificado: {len(filas_trad)} caracteres")
    con_es = sum(1 for f in filas_palabras if f["significado_es"])
    print(f"  palabras: {len(filas_palabras)}  | con español: {con_es}  | con grabación: "
          f"{sum(f['audio'] for f in filas_palabras)}")
    print(f"  frases esenciales: {len(filas_frases)}")
    print("  camino: " + ", ".join(f"{len(r)} {t.replace('_', ' ')}" for t, r in tablas_camino.items()))
    print(f"  curvas de tono: {len(filas_curvas)}")
    if problemas:
        print(f"  avisos ({len(problemas)}):")
        for p in problemas[:30]:
            print("   -", p)


if __name__ == "__main__":
    construir()
