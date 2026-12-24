"""
camino.py
─────────
«El camino»: las unidades del curso, con sus palabras, su gramática y su
diálogo. Aquí se leen sus archivos y se revisa que cada oración se pueda
entender con lo que ya se enseñó.

Lo usa construir_db.py, que llena estas tablas de contenido.db:
    unidades          una fila por unidad (una flor de la rama)
    unidad_palabras   qué palabras enseña cada una, en orden
    gramatica         los puntos de gramática de cada unidad
    oraciones         los ejemplos de cada punto, las líneas del diálogo y la
                      lectura
    preguntas_lectura las preguntas de cada lectura
    unidad_caracteres qué caracteres se escriben a mano en cada una
    guiones           los guiones para practicar con otra persona, por nivel
    guion_frases      las frases que le sirven a cada papel

Archivos en herramientas_datos/fuentes/camino/:
    hskN.txt            las unidades del nivel N (el formato se explica ahí)
    palabras_hskN.tsv   la lista de palabras del examen, con su glosa corta
    escritura.txt       los caracteres que el temario pide escribir a mano
    guiones.txt         los guiones para dos personas (el formato se explica ahí)

Qué se revisa (lo que falle sale como aviso al construir y como error al
validar):
    · las unidades enseñan todas las palabras de la lista, una sola vez;
    · cada unidad tiene de 8 a 26 palabras, gramática y un diálogo; desde
      HSK 2, además, una lectura con sus preguntas, y desde HSK 4 un párrafo
      para escribir, con palabras que ya se vieron;
    · están todos los puntos de gramática del temario;
    · cada oración usa solo palabras de su unidad o de las anteriores;
    · cada nivel trae sus guiones, de dos papeles con metas y frases;
    · el pinyin de cada oración cuadra con sus caracteres.

Solo usa la biblioteca estándar de Python.
"""

import json
import math
import os
import re

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETA = os.path.join(RAIZ, "herramientas_datos", "fuentes", "camino")

# Puntos de gramática del temario que cubre cada nivel del camino.
PUNTOS = {1: range(1, 71), 2: range(71, 149), 3: range(149, 245), 4: range(245, 340),
          5: range(340, 410), 6: range(410, 460)}
NIVELES = tuple(PUNTOS)

# Desde este nivel cada unidad trae una lectura corta.
PRIMERO_CON_LECTURA = 2

# Y desde este, lecturas más largas y un párrafo para escribir.
PRIMERO_CON_PARRAFO = 4

MIN_PALABRAS, MAX_PALABRAS = 8, 26

# A mano, en HSK 1, no más de estos por unidad: los que sobran son los de
# HSK 2, donde el temario no agrega ninguno.
A_MANO_AL_EMPEZAR = 3

GUIONES_POR_NIVEL = 2
_HAN = re.compile("[㐀-鿿]+")


def ruta_unidades(nivel):
    return os.path.join(CARPETA, f"hsk{nivel}.txt")


def ruta_palabras(nivel):
    return os.path.join(CARPETA, f"palabras_hsk{nivel}.tsv")


def leer_escritura():
    """{nivel del camino desde el que se practican: [caracteres]}."""
    with open(os.path.join(CARPETA, "escritura.txt"), encoding="utf-8") as f:
        lineas = [l.strip().split(" | ") for l in f if l.strip() and not l.startswith("#")]
    return {int(nivel): list(caracteres) for nivel, caracteres in lineas}


def leer_guiones():
    """guiones.txt → [{"nivel", …, "papeles": [{"quien_es", …, "metas_es": [], "frases": [campos]}]}]."""
    guiones = []
    ruta = os.path.join(CARPETA, "guiones.txt")
    with open(ruta, encoding="utf-8") as f:
        for n, linea in enumerate(f, start=1):
            marca, resto, donde = linea[:1], linea[1:].strip(), f"guiones.txt:{n}"
            if not linea.strip() or marca == "#":
                continue
            if marca == "@":
                nivel, *campos = _campos(resto, 6, donde)
                guiones.append({"nivel": int(nivel), "papeles": [], **dict(zip(
                    ("caracter", "titulo_es", "titulo_en", "escena_es", "escena_en"), campos))})
            elif marca == "&":
                es, en = _campos(resto, 2, donde)
                guiones[-1]["papeles"].append(
                    {"quien_es": es, "quien_en": en, "metas_es": [], "metas_en": [], "frases": []})
            elif marca == "-":
                es, en = _campos(resto, 2, donde)
                guiones[-1]["papeles"][-1]["metas_es"].append(es)
                guiones[-1]["papeles"][-1]["metas_en"].append(en)
            elif marca == ">":
                guiones[-1]["papeles"][-1]["frases"].append(_campos(resto, 4, donde))
            else:
                raise SystemExit(f"{donde}: no se entiende la marca «{marca}»")
    return guiones


def otras_lecturas():
    """
    Las que enseña la gramática (líneas con &): {(chino, pinyin)}. Son las de
    un carácter que la lista ya trae con otra: 还 huán, además de hái.
    """
    return {(chino, py) for n in NIVELES for u in leer_unidades(n)["unidades"] for chino, py in u["extras"].items()}


def _campos(linea, cuantos, donde):
    partes = [p.strip() for p in linea.split(" | ")]
    if len(partes) != cuantos or not all(partes):
        raise SystemExit(f"{donde}: se esperaban {cuantos} campos y hay {len(partes)}")
    return partes


def leer_unidades(nivel):
    """Lee hskN.txt: {"personas": {nombre: pinyin}, "nombres": [...], "unidades": [...]}."""
    personas, nombres, glosario, unidades = {}, {}, {}, []
    ruta = ruta_unidades(nivel)
    with open(ruta, encoding="utf-8") as f:
        for n, linea in enumerate(f, start=1):
            linea = linea.rstrip("\r\n")
            donde = f"{os.path.basename(ruta)}:{n}"
            marca, resto = linea[:1], linea[1:].strip()
            if not linea.strip():
                continue
            if marca == "~":
                nombre, py = _campos(resto, 2, donde)
                personas[nombre] = py
            elif marca == "*":
                nombre, py = _campos(resto, 2, donde)
                nombres[nombre] = py
            elif marca == "%":
                es, en = _campos(resto, 2, donde)
                glosario[es] = en
            elif marca == "@":
                num, caracter, tes, ten, mes, men = _campos(resto, 6, donde)
                unidades.append({
                    "numero": int(num), "caracter": caracter, "titulo_es": tes, "titulo_en": ten,
                    "meta_es": mes, "meta_en": men, "palabras": [], "extras": {}, "gramatica": [],
                    "dialogo_es": "", "dialogo_en": "", "dialogo": [],
                    "lectura_es": None, "lectura_en": None, "lectura": [], "preguntas": [],
                    "parrafo_es": None, "parrafo_en": None, "parrafo_palabras": None})
            elif marca == "+":
                unidades[-1]["palabras"] += resto.split()
            elif marca == "&":
                chino, py = _campos(resto, 2, donde)
                unidades[-1]["extras"][chino] = py
            elif marca == "#":
                if not unidades or " | " not in resto:
                    continue                     # comentario
                puntos, estructura, tes, ten, ees, een = _campos(resto, 6, donde)
                unidades[-1]["gramatica"].append({
                    # «-» es un repaso o una estructura útil que el temario no numera.
                    "puntos": [int(p) for p in puntos.split() if p != "-"],
                    "estructura_es": estructura,
                    "estructura_en": _al_ingles(estructura, glosario, donde),
                    "titulo_es": tes, "titulo_en": ten,
                    "explicacion_es": ees, "explicacion_en": een, "ejemplos": []})
            elif marca == "-":
                unidades[-1]["gramatica"][-1]["ejemplos"].append(_campos(resto, 4, donde))
            elif marca == "=":
                unidades[-1]["dialogo_es"], unidades[-1]["dialogo_en"] = _campos(resto, 2, donde)
            elif marca == ">":
                unidades[-1]["dialogo"].append(_campos(resto, 5, donde))
            elif marca == ":":
                unidades[-1]["lectura_es"], unidades[-1]["lectura_en"] = _campos(resto, 2, donde)
            elif marca == ".":
                unidades[-1]["lectura"].append(_campos(resto, 4, donde))
            elif marca == "?":
                pes, pen, *opciones = _campos(resto, 5, donde)
                parejas = [o.split(" / ") for o in opciones]
                if any(len(p) != 2 for p in parejas):
                    raise SystemExit(f"{donde}: cada opción va como «español / inglés»")
                unidades[-1]["preguntas"].append({
                    "pregunta_es": pes, "pregunta_en": pen,
                    "opciones_es": [p[0].strip() for p in parejas], "opciones_en": [p[1].strip() for p in parejas]})
            elif marca == "!":
                es, en, usar = _campos(resto, 3, donde)
                unidades[-1].update(parrafo_es=es, parrafo_en=en, parrafo_palabras=" ".join(usar.split()))
            else:
                raise SystemExit(f"{donde}: no se entiende la línea «{linea}»")
    return {"personas": personas, "nombres": nombres, "unidades": unidades}


def _al_ingles(estructura, glosario, donde):
    """«número + 个 + persona o cosa» → «number + 个 + person or thing»."""
    def cambia(m):
        if m.group(0) not in glosario:
            raise SystemExit(f"{donde}: falta «{m.group(0)}» en el glosario (líneas con %)")
        return glosario[m.group(0)]
    return re.sub(r"[a-záéíóúñ]+", cambia, estructura)


def clave_glosa(texto):
    """Lo que distingue a una glosa de otra: «dos (de algo)» → «dos»."""
    return re.split(r"[,;(]", texto)[0].strip() or texto


def se_puede_leer(texto, conocidas):
    """
    ¿Se puede partir [texto] en palabras de [conocidas]? Devuelve "" si sí, o
    el trozo que no se pudo partir.
    """
    for trozo in _HAN.findall(texto):
        alcanza = {0}
        for i in range(len(trozo)):
            if i in alcanza:
                alcanza |= {j for j in range(i + 1, len(trozo) + 1) if trozo[i:j] in conocidas}
        if len(trozo) not in alcanza:
            return trozo[max(alcanza):] or trozo
    return ""


def filas_del_camino(palabras_id, caracteres_id, partir, leer_tsv):
    """
    Los archivos del camino → filas de sus tablas.

    [palabras_id]: palabra → id en la tabla `palabras`; [caracteres_id], lo
    mismo con los caracteres.
    [partir]: (chino, pinyin) → (sílabas por carácter, palabras) o None.
    Devuelve ({tabla: filas}, problemas).
    """
    tablas = {"unidades": [], "unidad_palabras": [], "gramatica": [], "oraciones": [], "preguntas_lectura": [],
              "unidad_caracteres": [], "guiones": [], "guion_frases": []}
    guiones = leer_guiones()
    problemas, conocidas = [], set()
    # A mano: los del temario, en la primera unidad cuyas palabras los usan o,
    # para que a todas las de un nivel les toque lo mismo, en las que siguen.
    # Los de un nivel nuevo que ya se conocían van primero.
    escritura, por_escribir, en_espera = leer_escritura(), set(), []
    enseñados = []                       # los caracteres de las palabras vistas, en orden

    def frase(campos, donde):
        """Lo que comparten las oraciones del curso y las de los guiones."""
        chino, pinyin, es, en = campos
        falta = se_puede_leer(chino, conocidas)
        if falta:
            problemas.append(f"{donde}: «{chino}» usa algo que aún no se enseña («{falta}»)")
        partida = partir(chino, pinyin)
        if not partida:
            problemas.append(f"{donde}: el pinyin «{pinyin}» no cuadra con «{chino}»")
            return None
        silabas, trozos = partida
        return {"chino": chino, "pinyin": pinyin,
                "silabas": json.dumps(silabas, ensure_ascii=False),
                "palabras": json.dumps(trozos, ensure_ascii=False),
                "espanol": es, "ingles": en}

    def oracion(unidad_id, gramatica_id, orden, quien, quien_pinyin, campos, donde, lectura=0):
        if fila := frase(campos, donde):
            tablas["oraciones"].append({
                "id": len(tablas["oraciones"]) + 1, "unidad_id": unidad_id, "gramatica_id": gramatica_id,
                "lectura": lectura, "orden": orden, "quien": quien, "quien_pinyin": quien_pinyin, **fila})

    for nivel in NIVELES:
        curso = leer_unidades(nivel)
        conocidas |= set(curso["nombres"])
        lista = [f["palabra"] for f in leer_tsv(ruta_palabras(nivel), ["palabra", "es", "en"])]
        vistas, puntos = [], set()
        por_escribir |= set(escritura.get(nivel, []))
        for c in enseñados:
            if c in por_escribir:
                por_escribir.remove(c)
                en_espera.append(c)
        en_nivel = len(en_espera) + len({c for u in curso["unidades"] for p in u["palabras"] for c in p} & por_escribir)
        if nivel == 1:
            en_nivel = min(en_nivel, A_MANO_AL_EMPEZAR * len(curso["unidades"]))
        escritos = 0
        for u in curso["unidades"]:
            donde = f"camino {nivel}-{u['numero']}"
            unidad_id = nivel * 100 + u["numero"]
            tablas["unidades"].append({
                "id": unidad_id, "nivel": nivel, "numero": u["numero"], "caracter": u["caracter"],
                "titulo_es": u["titulo_es"], "titulo_en": u["titulo_en"],
                "meta_es": u["meta_es"], "meta_en": u["meta_en"],
                "dialogo_es": u["dialogo_es"], "dialogo_en": u["dialogo_en"],
                "lectura_es": u["lectura_es"], "lectura_en": u["lectura_en"],
                "parrafo_es": u["parrafo_es"], "parrafo_en": u["parrafo_en"],
                "parrafo_palabras": u["parrafo_palabras"]})
            if not MIN_PALABRAS <= len(u["palabras"]) <= MAX_PALABRAS:
                problemas.append(f"{donde}: tiene {len(u['palabras'])} palabras")
            if not u["gramatica"] or len(u["dialogo"]) < 5:
                problemas.append(f"{donde}: le falta gramática o diálogo")
            if nivel >= PRIMERO_CON_LECTURA and (
                    not u["lectura_es"] or len(u["lectura"]) < 4 or len(u["preguntas"]) < 2):
                problemas.append(f"{donde}: le falta la lectura o sus preguntas")
            if nivel >= PRIMERO_CON_PARRAFO and (
                    not u["parrafo_es"] or len(u["lectura"]) < 5 or len(u["preguntas"]) < 3):
                problemas.append(f"{donde}: le falta el párrafo, o su lectura es muy corta")
            for orden, palabra in enumerate(u["palabras"], start=1):
                vistas.append(palabra)
                if palabra not in palabras_id:
                    problemas.append(f"{donde}: «{palabra}» no está en la tabla de palabras")
                    continue
                tablas["unidad_palabras"].append(
                    {"unidad_id": unidad_id, "orden": orden, "palabra_id": palabras_id[palabra]})
            conocidas |= set(u["palabras"]) | set(u["extras"])
            for palabra in (u["parrafo_palabras"] or "").split():
                if se_puede_leer(palabra, conocidas):
                    problemas.append(f"{donde}: el párrafo pide «{palabra}», que aún no se enseña")
            enseñados += "".join(u["palabras"])
            for c in "".join(u["palabras"]):
                if c in por_escribir:
                    por_escribir.remove(c)
                    en_espera.append(c)
            tocan = math.ceil(en_nivel * u["numero"] / len(curso["unidades"])) - escritos
            for orden, c in enumerate(en_espera[:tocan], start=1):
                tablas["unidad_caracteres"].append(
                    {"unidad_id": unidad_id, "orden": orden, "caracter_id": caracteres_id[c]})
            escritos += len(en_espera[:tocan])
            del en_espera[:tocan]
            for g_orden, g in enumerate(u["gramatica"], start=1):
                puntos |= set(g["puntos"])
                if len(g["ejemplos"]) != 3:
                    problemas.append(f"{donde}: «{g['titulo_es']}» no tiene tres ejemplos")
                gramatica_id = len(tablas["gramatica"]) + 1
                tablas["gramatica"].append({
                    "id": gramatica_id, "unidad_id": unidad_id, "orden": g_orden,
                    "puntos": " ".join(map(str, g["puntos"])),
                    **{k: g[k] for k in ("estructura_es", "estructura_en", "titulo_es", "titulo_en",
                                         "explicacion_es", "explicacion_en")}})
                for orden, ejemplo in enumerate(g["ejemplos"], start=1):
                    oracion(unidad_id, gramatica_id, orden, "", "", ejemplo, donde)
            for orden, (quien, *linea) in enumerate(u["dialogo"], start=1):
                if quien not in curso["personas"]:
                    problemas.append(f"{donde}: no se sabe quién es «{quien}»")
                oracion(unidad_id, None, orden, quien, curso["personas"].get(quien, ""), linea, donde)
            for orden, linea in enumerate(u["lectura"], start=1):
                oracion(unidad_id, None, orden, "", "", linea, donde, lectura=1)
            for orden, p in enumerate(u["preguntas"], start=1):
                if any(len(set(p[k])) != 3 for k in ("opciones_es", "opciones_en")):
                    problemas.append(f"{donde}: «{p['pregunta_es']}» necesita tres opciones distintas")
                tablas["preguntas_lectura"].append({
                    "id": len(tablas["preguntas_lectura"]) + 1, "unidad_id": unidad_id, "orden": orden,
                    "pregunta_es": p["pregunta_es"], "pregunta_en": p["pregunta_en"],
                    "opciones_es": json.dumps(p["opciones_es"], ensure_ascii=False),
                    "opciones_en": json.dumps(p["opciones_en"], ensure_ascii=False)})

        suyos = [g for g in guiones if g["nivel"] == nivel]
        if len(suyos) != GUIONES_POR_NIVEL:
            problemas.append(f"camino HSK {nivel}: tiene {len(suyos)} guiones")
        for orden, g in enumerate(suyos, start=1):
            donde = f"guion HSK {nivel} «{g['titulo_es']}»"
            guion_id = nivel * 10 + orden        # así se guarda cuáles ya se practicaron
            if len(g["papeles"]) != 2 or any(len(p["metas_es"]) != 3 or len(p["frases"]) != 4 for p in g["papeles"]):
                problemas.append(f"{donde}: debe tener dos papeles, con tres metas y cuatro frases cada uno")
            tablas["guiones"].append({
                "id": guion_id, "orden": orden,
                **{k: g[k] for k in ("nivel", "caracter", "titulo_es", "titulo_en", "escena_es", "escena_en")},
                "papeles": json.dumps([{k: p[k] for k in p if k != "frases"} for p in g["papeles"]],
                                      ensure_ascii=False)})
            for papel, p in enumerate(g["papeles"]):
                for f_orden, campos in enumerate(p["frases"], start=1):
                    if fila := frase(campos, donde):
                        tablas["guion_frases"].append({
                            "id": len(tablas["guion_frases"]) + 1, "guion_id": guion_id, "papel": papel,
                            "orden": f_orden, **fila})

        if sorted(vistas) != sorted(lista):
            problemas.append(f"camino HSK {nivel}: faltan {sorted(set(lista) - set(vistas))}, sobran "
                             f"{sorted(set(vistas) - set(lista))} o hay repetidas")
        if puntos != set(PUNTOS[nivel]):
            problemas.append(f"camino HSK {nivel}: puntos de gramática que faltan "
                             f"{sorted(set(PUNTOS[nivel]) - puntos)} o sobran {sorted(puntos - set(PUNTOS[nivel]))}")
    if por_escribir or en_espera:
        problemas.append(f"camino: caracteres que nadie escribe a mano: {sorted(por_escribir)} {en_espera}")
    return tablas, problemas
