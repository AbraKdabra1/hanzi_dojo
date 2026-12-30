"""
temas.py
────────
«HSK 7-9, por temas»: textos cortos para elegir de qué leer cuando se acaba
el camino. Hay un tema por cada uno de los 29 del temario, repartidos en sus
cinco grupos, y cada texto trae su traducción, sus palabras de HSK 7-9 y tres
preguntas.

Lo usa construir_db.py, que los guarda en las mismas tablas que los libros de
«Leer» (un tema es un libro de tipo «tema»; cada texto, un capítulo).

Archivos en herramientas_datos/fuentes/temas/, uno por grupo (el número con
que empieza el nombre es el del grupo). Cada línea empieza con una marca:

    * 李冰 | Lǐ Bīng                  nombre propio (se subraya; vale en todos)
    + 流经 | liújīng                   palabra que las listas no traen o leen mal
    - 都会                            palabra que aquí siempre sale por error
                                      (都 + 会) o que no vale la pena listar
    @ 际 | 人际交往 | título es | título en | de qué trata es | de qué trata en
                                      empieza un tema
    = 中文标题 | título es | título en  empieza un texto
    . 中文……                           un párrafo
    > …                               su traducción al español
    < …                               y al inglés
    : 大片 | gran extensión | large stretch
                                      lo que una palabra quiere decir en este
                                      texto; también sirve para agregarla a su
                                      lista, aunque no sea de HSK 7-9. Antes
                                      del primer tema vale para todos.
    ? pregunta es | pregunta en | bien es / en | mal es / en | mal | mal

Marcas dentro del chino:
    只{zhī}     lectura de un carácter, si la automática se equivoca
    中国_家      aquí termina una palabra, si se partió mal

El pinyin sale de la lista HSK y de CC-CEDICT (sin pypinyin), con las mismas
reglas que los libros. Las palabras de cada texto son las de HSK 7-9 que el
camino no enseña: se buscan solas.

Solo usa la biblioteca estándar de Python.
"""

import glob
import json
import os
import random
import re

from pinyin_util import num_a_acentos

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETA = os.path.join(RAIZ, "herramientas_datos", "fuentes", "temas")

NIVEL = 7

# Cuántos tiene cada grupo en el temario.
TEMAS_POR_GRUPO = {1: 6, 2: 8, 3: 5, 4: 6, 5: 4}
FUENTE = "Texto escrito para Meizi Hanzi, con ayuda de IA."

# Un carácter suelto (que no quedó en ninguna palabra) se lee así, aunque su
# lectura más común en los diccionarios sea otra.
SUELTOS = {
    "的": "de", "了": "le", "着": "zhe", "还": "hái", "都": "dōu", "只": "zhǐ", "为": "wèi", "长": "cháng",
    "和": "hé", "与": "yǔ", "会": "huì", "要": "yào", "把": "bǎ", "被": "bèi", "将": "jiāng", "当": "dāng",
    "种": "zhǒng", "重": "zhòng", "中": "zhōng", "好": "hǎo", "看": "kàn", "便": "biàn", "几": "jǐ", "过": "guò",
    "行": "xíng", "发": "fā", "间": "jiān", "教": "jiāo", "数": "shù", "空": "kōng", "相": "xiāng", "更": "gèng",
    "分": "fēn", "处": "chù", "难": "nán", "少": "shǎo", "那": "nà", "哪": "nǎ", "得": "de", "地": "de",
}


class ErrorTema(Exception):
    pass


def es_han(c):
    return "一" <= c <= "鿿" or "㐀" <= c <= "䶿"


def _campos(linea, cuantos, donde):
    partes = [p.strip() for p in linea.split(" | ")]
    if len(partes) != cuantos or not all(partes):
        raise ErrorTema(f"{donde}: se esperaban {cuantos} campos y hay {len(partes)}")
    return partes


def _limpiar(texto, donde):
    """'一只{zhī}鸟_飞' → ('一只鸟飞', {1: 'zhī'}, {3})"""
    limpio, lecturas, cortes, i = [], {}, set(), 0
    while i < len(texto):
        c = texto[i]
        if c == "{":
            fin = texto.find("}", i)
            if fin < 0 or not limpio or not es_han(limpio[-1]):
                raise ErrorTema(f"{donde}: lectura {{..}} mal puesta")
            lecturas[len(limpio) - 1] = texto[i + 1:fin].strip()
            i = fin
        elif c == "_":
            cortes.add(len(limpio))
        else:
            limpio.append(c)
        i += 1
    return "".join(limpio), lecturas, cortes


def leer_temas():
    """([tema, …], {"*": nombres propios, "+": palabras extra, "-": las que no, ":": glosas})."""
    temas, extra = [], {"*": {}, "+": {}, "-": set(), ":": {}}
    for ruta in sorted(glob.glob(os.path.join(CARPETA, "*.txt"))):
        grupo = int(os.path.basename(ruta)[0])
        with open(ruta, encoding="utf-8") as f:
            for n, linea in enumerate(f, start=1):
                linea = linea.strip()
                donde = f"{os.path.basename(ruta)}:{n}"
                marca, resto = linea[:1], linea[1:].strip()
                if not linea or marca == "#":
                    continue
                if marca in "*+":
                    palabra, py = _campos(resto, 2, donde)
                    extra[marca][palabra] = py
                elif marca == "-":
                    extra["-"] |= set(resto.split())
                elif marca == "@":
                    caracter, titulo, tes, ten, des, den = _campos(resto, 6, donde)
                    temas.append({"grupo": grupo, "caracter": caracter, "titulo": titulo, "titulo_es": tes,
                                  "titulo_en": ten, "descripcion": des, "descripcion_en": den, "textos": []})
                elif marca == "=":
                    titulo, tes, ten = _campos(resto, 3, donde)
                    temas[-1]["textos"].append({"titulo": titulo, "titulo_es": tes, "titulo_en": ten,
                                                "parrafos": [], "preguntas": [], "glosas": {}})
                elif marca == ".":
                    chino, lecturas, cortes = _limpiar(resto, donde)
                    temas[-1]["textos"][-1]["parrafos"].append(
                        {"chino": chino, "lecturas": lecturas, "cortes": cortes, "espanol": "", "ingles": ""})
                elif marca in "<>":
                    temas[-1]["textos"][-1]["parrafos"][-1]["espanol" if marca == ">" else "ingles"] = resto
                elif marca == ":":
                    palabra, es, en = _campos(resto, 3, donde)
                    (temas[-1]["textos"][-1]["glosas"] if temas else extra[":"])[palabra] = (es, en)
                elif marca == "?":
                    pes, pen, *opciones = _campos(resto, 6, donde)
                    parejas = [o.split(" / ") for o in opciones]
                    if any(len(p) != 2 for p in parejas):
                        raise ErrorTema(f"{donde}: cada opción va como «español / inglés»")
                    temas[-1]["textos"][-1]["preguntas"].append(
                        {"es": pes, "en": pen, "opciones": [(a.strip(), b.strip()) for a, b in parejas]})
                else:
                    raise ErrorTema(f"{donde}: no se entiende la línea «{linea[:30]}…»")
    return temas, extra


def partir(texto, conocidas, cortes=()):
    """
    Parte un texto chino en palabras: las menos que se pueda; si empatan, las
    que menos caracteres sueltos dejen y, si aún empatan, las más conocidas
    (中国 + 有, no 中 + 国有). [conocidas]: palabra → qué tan rara es.
    Devuelve [(inicio, fin), …].
    """
    mejor = [((0, 0, 0), [])] + [None] * len(texto)
    for i in range(len(texto)):
        if mejor[i] is None:
            continue
        (n, sueltos, raras), camino = mejor[i]
        for largo in range(1, 9):
            j = i + largo
            if j > len(texto) or any(i < c < j for c in cortes):
                break
            if largo > 1 and texto[i:j] not in conocidas:
                continue
            nuevo = (n + 1, sueltos + (largo == 1), raras + (largo > 1 and conocidas[texto[i:j]]))
            if mejor[j] is None or nuevo < mejor[j][0]:
                mejor[j] = (nuevo, camino + [(i, j)])
    return mejor[-1][1]


class Lector:
    """Pinyin y palabras de un texto, con lo que la base ya sabe."""

    def __init__(self, filas_palabras, filas_caracteres, cedict, extra, silabas_de):
        self.nombres = {n: silabas_de(py) for n, py in extra["*"].items()}
        self.fuera = extra["-"]
        self.glosas = extra[":"]
        self.sueltos = {f["caracter"]: f["pinyin"] for f in filas_caracteres} | SUELTOS
        self.hsk = {f["palabra"]: f for f in filas_palabras}
        self.nivel = {f["caracter"]: f["nivel_hsk"] for f in filas_caracteres}
        self.dudosas = {}                          # palabra → sus lecturas, si tiene varias
        lecturas = {}
        for simp, py in cedict:
            # Sin nombres propios ni letras: «Zhong1 guo2» ya viene en minúsculas.
            if py and len(simp) > 1 and all(map(es_han, simp)) and len(py.split()) == len(simp):
                lecturas.setdefault(simp, []).append(py)
        self.palabras = {}
        for simp, varias in lecturas.items():
            unicas = list(dict.fromkeys(varias))
            if len(unicas) > 1:
                self.dudosas[simp] = unicas
            self.palabras[simp] = [num_a_acentos(s) for s in unicas[0].split()]
        for f in filas_palabras:
            if len(f["palabra"]) > 1:
                self.palabras[f["palabra"]] = [
                    "r" if s == "_" else num_a_acentos(s) for s in f["pinyin_num"].split()]
                self.dudosas.pop(f["palabra"], None)
        for p in self.fuera:
            self.palabras.pop(p, None)
        self.palabras |= {p: silabas_de(py) for p, py in extra["+"].items()} | self.nombres
        # Qué tan rara es cada una: su nivel; más, si no está en las listas.
        self.conocidas = {p: (self.hsk[p]["nivel_examen"] or self.hsk[p].get("nivel_hsk", NIVEL)) if p in self.hsk
                          else NIVEL + 2 for p in self.palabras} | {n: 0 for n in self.nombres}

    def leer(self, texto, lecturas=None, cortes=()):
        """(una sílaba por carácter, [(inicio, fin), …] de sus palabras)."""
        from preparar_libros import ajustar_lecturas
        trozos = partir(texto, self.conocidas, cortes)
        silabas, en_palabra = [""] * len(texto), set()
        for a, b in trozos:
            if b - a > 1:
                silabas[a:b] = self.palabras[texto[a:b]]
                en_palabra.update(range(a, b))
            elif es_han(texto[a]):
                silabas[a] = self.sueltos.get(texto[a], "")
        ajustar_lecturas(texto, silabas, en_palabra, lecturas)
        return silabas, trozos

    def nombres_en(self, texto, trozos):
        return [[a, b] for a, b in trozos if texto[a:b] in self.nombres]

    def nuevas(self, texto, trozos, glosas):
        """Las palabras de HSK 7-9 de un texto (y las de [glosas]), en orden."""
        return [p for p in dict.fromkeys(texto[a:b] for a, b in trozos)
                if p in glosas or (self.hsk.get(p, {}).get("nivel_examen") == NIVEL
                                   and p not in self.nombres and p not in self.fuera)]

    def renglon(self, palabra, glosas):
        """Una palabra de la lista de un texto, con lo que quiere decir en él."""
        f = self.hsk.get(palabra)
        es, en = glosas.get(palabra) or self.glosas.get(palabra) or (f["breve_es"] or _primera(f["significado_es"]),
                                         f["breve_en"] or _primera(f["significado_en"]))
        py = f["pinyin"] if f else "".join(self.palabras.get(palabra) or [self.sueltos[palabra]])
        return {"chino": palabra, "pinyin": py, "espanol": es, "ingles": en}


def _primera(texto):
    """La primera acepción que explica algo: es lo que cabe en la lista."""
    texto = re.sub(r"\s*\((?:CL:|Tw\)|Taiwan pr)[^)]*\)", "", texto or "")
    acepciones = [a for a in re.split(r";\s*", texto) if not re.match(r"surname |short name|abbr\. |CL:|(?:old )?variant of|see ", a)]
    return acepciones[0] if acepciones else ""


def filas_de_temas(lector, primer_libro, primer_capitulo, primer_parrafo, primera_pregunta):
    """({tabla: filas}, problemas), con ids que siguen a los de los libros."""
    tablas = {"libros": [], "capitulos": [], "parrafos": [], "preguntas": []}
    problemas = []
    temas, _ = leer_temas()
    for lid, tema in enumerate(temas, primer_libro):
        clave = f"tema-{tema['titulo']}"
        titulo, _ = lector.leer(tema["titulo"])
        caracteres = conocidos = 0
        for orden, texto in enumerate(tema["textos"], 1):
            donde = f"tema {tema['titulo']}, «{texto['titulo']}»"
            cid = primer_capitulo + len(tablas["capitulos"])
            limpio, lecturas, cortes = _limpiar(texto["titulo"], donde)
            silabas, _ = lector.leer(limpio, lecturas, cortes)
            nuevas = {}
            if len(texto["parrafos"]) < 3 or len(texto["preguntas"]) != 3:
                problemas.append(f"{donde}: lleva al menos tres párrafos y tres preguntas")
            for po, p in enumerate(texto["parrafos"], 1):
                if not p["espanol"] or not p["ingles"]:
                    problemas.append(f"{donde}: el párrafo {po} no está traducido")
                sil, trozos = lector.leer(p["chino"], p["lecturas"], p["cortes"])
                nuevas |= dict.fromkeys(lector.nuevas(p["chino"], trozos, texto["glosas"]))
                en_nombre = {i for a, b in lector.nombres_en(p["chino"], trozos) for i in range(a, b)}
                for i, c in enumerate(p["chino"]):
                    if es_han(c) and i not in en_nombre:
                        caracteres += 1
                        conocidos += 1 <= lector.nivel.get(c, 0) <= NIVEL
                for c, s in zip(p["chino"], sil):
                    if es_han(c) and not s:
                        problemas.append(f"{donde}: no se sabe cómo se lee «{c}»")
                tablas["parrafos"].append({
                    "id": primer_parrafo + len(tablas["parrafos"]), "capitulo_id": cid, "orden": po,
                    "chino": p["chino"], "pinyin": json.dumps(sil, ensure_ascii=False),
                    "nombres": json.dumps(lector.nombres_en(p["chino"], trozos)),
                    "espanol": p["espanol"], "ingles": p["ingles"]})
            if len(nuevas) < 8:
                problemas.append(f"{donde}: solo tiene {len(nuevas)} palabras de HSK 7-9")
            tablas["capitulos"].append({
                "id": cid, "libro_id": lid, "orden": orden, "titulo": limpio,
                "titulo_pinyin": " ".join(s for s in silabas if s),
                "titulo_es": texto["titulo_es"], "titulo_en": texto["titulo_en"], "origen": "",
                "palabras": json.dumps([lector.renglon(p, texto["glosas"]) for p in nuevas], ensure_ascii=False)})
            if set(texto["glosas"]) - set(nuevas):
                problemas.append(f"{donde}: explica palabras que no usa: {set(texto['glosas']) - set(nuevas)}")
            for k, q in enumerate(texto["preguntas"], 1):
                for idioma in (0, 1):
                    if len({o[idioma] for o in q["opciones"]}) != 4:
                        problemas.append(f"{donde}: la pregunta {k} necesita cuatro opciones distintas")
                orden_op = list(range(4))
                random.Random(f"{clave}:{orden}:{k}").shuffle(orden_op)
                tablas["preguntas"].append({
                    "id": primera_pregunta + len(tablas["preguntas"]), "capitulo_id": cid, "orden": k,
                    "pregunta_es": q["es"], "pregunta_en": q["en"],
                    "opciones_es": json.dumps([q["opciones"][i][0] for i in orden_op], ensure_ascii=False),
                    "opciones_en": json.dumps([q["opciones"][i][1] for i in orden_op], ensure_ascii=False),
                    "correcta": orden_op.index(0)})
        tablas["libros"].append({
            "id": lid, "clave": clave, "titulo": tema["titulo"], "titulo_pinyin": " ".join(titulo),
            "titulo_es": tema["titulo_es"], "titulo_en": tema["titulo_en"], "nivel_hsk": NIVEL, "tipo": "tema",
            "grupo": tema["grupo"], "caracter": tema["caracter"],
            "descripcion": tema["descripcion"], "descripcion_en": tema["descripcion_en"], "fuente": FUENTE,
            "cobertura": round(conocidos / caracteres, 4), "caracteres": caracteres})
    return tablas, problemas
