"""
validar_db.py
─────────────
Revisa que assets/db/contenido.db cumpla lo que la app promete.
Si algo falla, termina con código 1 (la integración continua lo marca en rojo).

Uso:
    python herramientas_datos/validar_db.py
    python herramientas_datos/validar_db.py --permitir-incompleto
        (no exige traducciones al español ni ejemplos; útil mientras se traduce)

Qué comprueba:
    1. Niveles HSK 3.0 oficiales (GF 0025-2021): 300 caracteres en cada nivel
       del 1 al 6 y 1,200 en 7-9, idénticos a hsk30-chars.csv.
    2. Lista oficial de escritura a mano: 300 / 400 / 500.
    3. Cada carácter tiene radical Kangxi (1-214) y los 214 radicales existen
       y se pueden practicar.
    4. Pinyin con formato válido; significados no vacíos en los caracteres HSK.
    5. Trazos y medianas se pueden leer y tienen la misma cantidad.
    6. Español: todos los caracteres HSK tienen significado en español.
    7. Ejemplos: cada ejemplo contiene su carácter, su pinyin tiene una sílaba
       por carácter chino y hay cobertura mínima en HSK.
    8. La versión de la base coincide con lib/datos/version_contenido.dart.
    9. Libros de «Leer»: el pinyin está al día (preparar_libros.py), cada
       carácter chino tiene una sílaba válida, los caracteres se pueden
       consultar en la app y los libros ADAPTADOS cumplen la cobertura
       mínima de su nivel (libros.COBERTURA_MINIMA). Los temas de HSK 7-9
       (temas.py) están completos y en los dos idiomas.
   10. Vocabulario: ~10,900 palabras con su pinyin alineado.
   11. Frases esenciales: todas las del archivo están en la base, cada
       situación tiene al menos 4 (las opciones de los ejercicios), cada
       carácter se lee con una lectura suya (o en tono neutro; 一 y 不 cambian
       de tono al hablar), está en la base y su sílaba tiene grabación.
   12. El camino: las unidades cubren la lista del examen y el temario de
       gramática, y cada oración usa solo lo ya enseñado (ver camino.py).
   13. Curvas de tono: 20 puntos cada una, solo de palabras de una o dos
       sílabas con grabación, y suficientes en cada nivel para practicar.
"""

import csv
import json
import os
import re
import sqlite3
import sys
from collections import Counter, defaultdict

import camino
import temas
from construir_db import (FRASES, LISTA_SILABAS, SITUACIONES, leer_cedict, leer_tsv_simple,
                          repartir_pinyin, silabas_validas)
from pinyin_util import acentos_a_num, normalizar_num

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB = os.path.join(RAIZ, "assets", "db", "contenido.db")
HSK = os.path.join(RAIZ, "herramientas_datos", "fuentes", "hsk30", "hsk30-chars.csv")
VERSION_DART = os.path.join(RAIZ, "lib", "datos", "version_contenido.dart")

PERMITIR_INCOMPLETO = "--permitir-incompleto" in sys.argv
COBERTURA_MINIMA_EJEMPLOS = 0.90   # fracción de caracteres HSK con al menos 1 ejemplo

errores, avisos = [], []


def error(msg):
    errores.append(msg)


def aviso(msg):
    avisos.append(msg)


def contar_silabas(pinyin, validas):
    """
    Cuántas sílabas tiene un texto en pinyin con acentos ("wǒ xǐhuan chá." → 4).
    Cada palabra se parte en el MENOR número de sílabas válidas; None si no
    se puede partir.
    """
    total = 0
    for trozo in re.split(r"[\s'’\-·]+", pinyin.lower()):
        planas = "".join(acentos_a_num(ch)[:-1] for ch in trozo if ch.isalpha())
        if not planas:
            continue
        infinito = 10 ** 9
        mejor = [0] + [infinito] * len(planas)
        for i in range(len(planas)):
            if mejor[i] == infinito:
                continue
            for j in range(i + 1, min(len(planas), i + 6) + 1):
                if planas[i:j] in validas and mejor[i] + 1 < mejor[j]:
                    mejor[j] = mejor[i] + 1
        if mejor[-1] == infinito:
            return None
        total += mejor[-1]
    return total


def main():
    if not os.path.exists(DB):
        print(f"No existe {DB}. Corre primero construir_db.py")
        sys.exit(1)
    con = sqlite3.connect(DB)
    q = lambda sql, *a: con.execute(sql, a).fetchall()  # noqa: E731

    # 1. Niveles oficiales ────────────────────────────────────────────────
    oficial = {}
    escritura_oficial = {}
    with open(HSK, encoding="utf-8") as f:
        for fila in csv.DictReader(f):
            oficial[fila["Hanzi"]] = 7 if fila["Level"] == "7-9" else int(fila["Level"])
            if fila["WritingLevel"]:
                escritura_oficial[fila["Hanzi"]] = int(fila["WritingLevel"])

    en_db = {c: n for c, n in q("SELECT caracter, nivel_hsk FROM caracteres WHERE nivel_hsk > 0")}
    conteo = Counter(en_db.values())
    esperado = {1: 300, 2: 300, 3: 300, 4: 300, 5: 300, 6: 300, 7: 1200}
    for nivel, n in esperado.items():
        if conteo.get(nivel, 0) != n:
            error(f"Nivel {nivel}: {conteo.get(nivel, 0)} caracteres (se esperaban {n})")
    distintos = [c for c in oficial if en_db.get(c) != oficial[c]]
    if distintos:
        error(f"{len(distintos)} caracteres con nivel distinto al oficial: {''.join(distintos[:20])}")
    sobrantes = [c for c in en_db if c not in oficial]
    if sobrantes:
        error(f"Caracteres marcados como HSK que no están en la lista oficial: {''.join(sobrantes)}")

    # 2. Escritura a mano ─────────────────────────────────────────────────
    esc = dict(q("SELECT caracter, nivel_escritura FROM caracteres WHERE nivel_escritura IS NOT NULL"))
    if esc != escritura_oficial:
        error("La lista de escritura a mano no coincide con la oficial")
    c_esc = Counter(esc.values())
    if c_esc != Counter({1: 300, 2: 400, 3: 500}):
        error(f"Escritura a mano por nivel: {dict(c_esc)} (se esperaba 300/400/500)")

    # 3. Radicales ────────────────────────────────────────────────────────
    sin_radical = q("SELECT caracter FROM caracteres WHERE radical NOT BETWEEN 1 AND 214")
    if sin_radical:
        error(f"{len(sin_radical)} caracteres sin radical válido: {sin_radical[:10]}")
    numeros = [n for (n,) in q("SELECT numero FROM radicales ORDER BY numero")]
    if numeros != list(range(1, 215)):
        error("La tabla de radicales no tiene exactamente los números 1 a 214")
    sin_practica = q("SELECT numero FROM radicales WHERE caracter_id IS NULL")
    if sin_practica:
        error(f"Radicales sin trazos para practicar: {sin_practica}")
    hsk_sin_familia = q("SELECT count(*) FROM radicales WHERE total_hsk = 0")[0][0]
    if hsk_sin_familia:
        aviso(f"{hsk_sin_familia} radicales no tienen ningún carácter HSK en su familia (normal en radicales raros)")

    # 4. Pinyin y significados ────────────────────────────────────────────
    malos = [(c, p) for c, p, n in q("SELECT caracter, pinyin_num, nivel_hsk FROM caracteres")
             if not re.fullmatch(r"[a-zv]+[1-5]", p) and n > 0]
    if malos:
        error(f"Pinyin con formato inválido en caracteres HSK: {malos[:10]}")
    vacios = q("SELECT caracter FROM caracteres WHERE nivel_hsk > 0 AND significado_en = ''")
    if vacios:
        error(f"Caracteres HSK sin significado en inglés: {vacios[:10]}")

    # 5. Trazos ───────────────────────────────────────────────────────────
    for c, s, m, n in q("SELECT caracter, trazos_svg, medianas, num_trazos FROM caracteres"):
        try:
            ls, lm = json.loads(s), json.loads(m)
        except json.JSONDecodeError:
            error(f"{c}: trazos o medianas no son JSON válido")
            continue
        if not (len(ls) == len(lm) == n > 0):
            error(f"{c}: {len(ls)} trazos, {len(lm)} medianas, num_trazos={n}")

    # 6. Español ──────────────────────────────────────────────────────────
    sin_es = [c for (c,) in q("SELECT caracter FROM caracteres WHERE nivel_hsk > 0 "
                               "AND (significado_es IS NULL OR significado_es = '')")]
    if sin_es:
        msg = f"{len(sin_es)} de 3000 caracteres HSK sin significado en español"
        (aviso if PERMITIR_INCOMPLETO else error)(msg)

    # 7. Ejemplos ─────────────────────────────────────────────────────────
    for c, chino in q("SELECT c.caracter, e.chino FROM ejemplos e JOIN caracteres c ON c.id = e.caracter_id"):
        if c not in chino:
            error(f"El ejemplo «{chino}» no contiene {c}")
    cedict = leer_cedict()
    validas = silabas_validas(cedict)
    han = re.compile("[\u3400-\u9fff]")
    desparejos = [(chino, pinyin) for chino, pinyin in q("SELECT DISTINCT chino, pinyin FROM ejemplos")
                  if contar_silabas(pinyin, validas) != len(han.findall(chino))]
    if desparejos:
        error(f"{len(desparejos)} ejemplos con pinyin incompleto o de más, p. ej.: {desparejos[:3]}")
    con_ejemplo = q("SELECT count(DISTINCT e.caracter_id) FROM ejemplos e "
                    "JOIN caracteres c ON c.id = e.caracter_id WHERE c.nivel_hsk > 0")[0][0]
    cobertura = con_ejemplo / 3000
    sin_traducir = q("SELECT count(*) FROM ejemplos WHERE espanol IS NULL OR espanol = ''")[0][0]
    if cobertura < COBERTURA_MINIMA_EJEMPLOS:
        msg = f"Solo {con_ejemplo} de 3000 caracteres HSK tienen ejemplos ({cobertura:.0%})"
        (aviso if PERMITIR_INCOMPLETO else error)(msg)
    if sin_traducir:
        msg = f"{sin_traducir} ejemplos sin traducción al español"
        (aviso if PERMITIR_INCOMPLETO else error)(msg)

    # 9. Libros ──────────────────────────────────────────────────────────
    import libros as L
    existentes = {c for (c,) in q("SELECT caracter FROM caracteres")}
    try:
        fuentes_libros = {l["clave"]: l for l in L.todos_los_libros()}
    except L.ErrorLibro as e:
        error(f"Libro mal escrito: {e}")
        fuentes_libros = {}
    generado = json.load(open(L.GENERADO, encoding="utf-8")) if os.path.exists(L.GENERADO) else {}
    for clave, libro in fuentes_libros.items():
        if generado.get(clave, {}).get("huella") != libro["huella"]:
            error(f"El pinyin de {libro['archivo']} no está al día: corre preparar_libros.py")
    en_db_libros = {clave: (nivel, tipo, cob) for clave, nivel, tipo, cob in
                    q("SELECT clave, nivel_hsk, tipo, cobertura FROM libros")}
    fuentes_temas = temas.leer_temas()[0]
    if set(en_db_libros) != set(fuentes_libros) | {f"tema-{t['titulo']}" for t in fuentes_temas}:
        error("Los libros de la base no coinciden con las fuentes (vuelve a correr construir_db.py)")
    if Counter(t["grupo"] for t in fuentes_temas) != temas.TEMAS_POR_GRUPO:
        error(f"Temas de HSK 7-9: el temario tiene {temas.TEMAS_POR_GRUPO} por grupo")
    repetidos = [c for c, n in Counter(t["caracter"] for t in fuentes_temas).items() if n > 1]
    if repetidos:
        error(f"Temas de HSK 7-9 que comparten carácter en el camino: {''.join(repetidos)}")
    for clave, textos in q("SELECT l.clave, count(*) FROM libros l JOIN capitulos c ON c.libro_id = l.id "
                           "WHERE l.tipo = 'tema' GROUP BY l.id HAVING count(*) < 2"):
        error(f"{clave}: solo tiene {textos} texto(s)")
    for (clave,) in q("SELECT DISTINCT l.clave FROM libros l JOIN capitulos c ON c.libro_id = l.id "
                      "JOIN parrafos p ON p.capitulo_id = c.id WHERE l.tipo = 'tema' AND '' IN "
                      "(coalesce(l.titulo_en, ''), coalesce(l.descripcion_en, ''), coalesce(c.titulo_en, ''), "
                      "coalesce(p.ingles, ''), p.espanol, c.titulo_es, l.titulo_es)"):
        error(f"{clave}: le falta algo en inglés o en español")
    for clave, titulo, palabras in q("SELECT l.clave, c.titulo, c.palabras FROM capitulos c "
                                     "JOIN libros l ON l.id = c.libro_id WHERE l.tipo = 'tema'"):
        malas = [p["chino"] for p in json.loads(palabras) if not all(p.values())]
        if malas:
            error(f"{clave}, «{titulo}»: palabras sin pinyin o sin glosa: {malas}")
    for clave, (nivel, tipo, cob) in en_db_libros.items():
        if tipo == "adaptado" and cob < L.COBERTURA_MINIMA:
            error(f"Libro {clave} (HSK {nivel}): cobertura {cob:.1%} < {L.COBERTURA_MINIMA:.0%}")
    total_parrafos = 0
    for clave, chino, pinyin_json in q(
            "SELECT l.clave, p.chino, p.pinyin FROM parrafos p "
            "JOIN capitulos c ON c.id = p.capitulo_id JOIN libros l ON l.id = c.libro_id"):
        total_parrafos += 1
        silabas = json.loads(pinyin_json)
        if len(silabas) != len(chino):
            error(f"Libro {clave}: pinyin desalineado en «{chino[:15]}…»")
            continue
        for c, sil in zip(chino, silabas):
            if not L.es_han(c):
                continue
            plana = re.sub(r"\d", "", acentos_a_num(sil)) if sil else ""
            if plana not in validas:
                error(f"Libro {clave}: «{c}» con pinyin inválido {sil!r} en «{chino[:15]}…»")
            if c not in existentes:
                (aviso if en_db_libros.get(clave, (0, "original"))[1] == "original" else error)(
                    f"Libro {clave}: «{c}» no está en la base (no se podrá consultar)")

    # 9b. Preguntas de comprensión: tres por capítulo, cuatro opciones
    # distintas en cada idioma y la correcta dentro de rango.
    sin_preguntas = [f"{clave} {orden}" for clave, orden in q(
        "SELECT l.clave, c.orden FROM capitulos c JOIN libros l ON l.id = c.libro_id "
        "WHERE (SELECT count(*) FROM preguntas p WHERE p.capitulo_id = c.id) < 3")]
    if sin_preguntas:
        error(f"Capítulos con menos de 3 preguntas de comprensión: {sin_preguntas[:5]}")
    total_preguntas = 0
    for pid, pes, pen, oes, oen, correcta in q(
            "SELECT id, pregunta_es, pregunta_en, opciones_es, opciones_en, correcta FROM preguntas"):
        total_preguntas += 1
        oes, oen = json.loads(oes), json.loads(oen)
        if not pes.strip() or not pen.strip():
            error(f"Pregunta {pid}: texto vacío")
        if len(oes) != 4 or len(oen) != 4 or len(set(oes)) != 4 or len(set(oen)) != 4:
            error(f"Pregunta {pid}: se esperaban cuatro opciones distintas por idioma")
        if not 0 <= correcta < 4:
            error(f"Pregunta {pid}: respuesta correcta fuera de rango ({correcta})")

    # 10. Vocabulario ─────────────────────────────────────────────────────
    por_nivel = dict(q("SELECT nivel_hsk, count(*) FROM palabras GROUP BY nivel_hsk"))
    if sum(por_nivel.values()) < 10500:
        error(f"Solo {sum(por_nivel.values())} palabras HSK en la tabla palabras (se esperaban ~10,900)")
    sin_es_pal = q("SELECT count(*) FROM palabras WHERE significado_es IS NULL OR significado_es = ''")[0][0]
    if sin_es_pal:
        msg = f"{sin_es_pal} palabras HSK sin significado en español"
        (aviso if PERMITIR_INCOMPLETO else error)(msg)
    malas = []
    for palabra, pinyin_num in q("SELECT palabra, pinyin_num FROM palabras"):
        silabas = pinyin_num.split()
        if len(silabas) != len(palabra):
            malas.append(palabra)
            continue
        for c, sil in zip(palabra, silabas):
            if sil == "_":
                if c != "儿":
                    malas.append(palabra)
            elif re.sub(r"\d", "", sil) not in validas or not re.search(r"[1-5]$", sil):
                malas.append(palabra)
    if malas:
        error(f"{len(malas)} palabras con pinyin_num mal alineado, p. ej.: {malas[:5]}")
    total_palabras = sum(por_nivel.values())

    # 11. Frases esenciales ──────────────────────────────────────────────
    frases = q("SELECT id, situacion, chino, silabas, palabras, espanol, ingles FROM frases")
    faltan = sorted({int(f["id"]) for f in leer_tsv_simple(FRASES, ["id"])} - {f[0] for f in frases})
    if faltan:
        error(f"Frases que no entraron a la base: {faltan[:10]} (mira los avisos de construir_db.py)")
    por_situacion = Counter(f[1] for f in frases)
    pocas = [s for s in SITUACIONES if por_situacion[s] < 4]
    if pocas:
        error(f"Situaciones con menos de 4 frases: {pocas}")
    # Lecturas de cada carácter: CC-CEDICT más las oficiales de la base.
    lecturas = defaultdict(set)
    for c, entradas in cedict.items():
        lecturas[c] = {normalizar_num(py) for _orden, py, _acs in entradas}
    for c, pn, otras in q("SELECT caracter, pinyin_num, otras_lecturas FROM caracteres"):
        lecturas[c].add(pn)
        lecturas[c].update(acentos_a_num(x) for x in otras.split())
    grabadas = set(open(LISTA_SILABAS, encoding="utf-8").read().split())

    def con_grabacion(clave):
        """Como Audio.silabaDisponible: la sílaba, su variante o, si es neutra, otro tono."""
        candidatas = [clave, "_" + clave]
        if re.match(r"[jqxy]u", clave):
            candidatas.append(clave.replace("u", "v", 1))
        if clave.endswith("5"):
            candidatas += [f"{p}{clave[:-1]}{t}" for t in "1234" for p in ("", "_")]
        return any(x in grabadas for x in candidatas)

    def sin_num(x):
        return re.sub(r"\d", "", x)

    fuera_de_hsk = set()

    def revisar_oracion(nombre, chino, silabas_json, palabras_json, es, en):
        """Traducciones, una sílaba por carácter, lecturas reales y con grabación."""
        silabas, palabras = json.loads(silabas_json), json.loads(palabras_json)
        if not es.strip() or not en.strip():
            error(f"{nombre}: falta la traducción al español o al inglés")
        if (len(silabas) != len(chino)
                or "".join(p["chino"] for p in palabras) != "".join(han.findall(chino))):
            error(f"{nombre}: sílabas o palabras desalineadas con «{chino}»")
            return
        for c, sil in zip(chino, silabas):
            if not han.match(c):
                continue
            if c not in existentes:
                error(f"{nombre}: «{c}» no está en la base (no tiene trazos)")
            elif c not in en_db:
                fuera_de_hsk.add(c)
            if c == "儿" and sil == "r":       # erhua: va con la sílaba de antes
                continue
            num = acentos_a_num(sil) if sil else ""
            # El temario enseña 嗯 como ǹg; el diccionario solo trae «en».
            propias = lecturas.get(c, set()) | ({"ng4"} if c == "嗯" else set())
            cambia = num.endswith("5") or c in "一不"
            if not num or not (num in propias or (cambia and sin_num(num) in {sin_num(x) for x in propias})):
                error(f"{nombre}: «{c}» se lee «{sil}», que no es una lectura suya "
                      f"({' '.join(sorted(propias))})")
            elif not con_grabacion(num):
                error(f"{nombre}: no hay grabación para «{sil}» ({c})")

    for fid, situacion, *resto in frases:
        if situacion not in SITUACIONES:
            error(f"Frase {fid}: situación desconocida «{situacion}»")
        revisar_oracion(f"Frase {fid}", *resto)
    if fuera_de_hsk:
        aviso(f"Frases con caracteres fuera de HSK: {''.join(sorted(fuera_de_hsk))}")

    # 7 bis. El camino: unidades, gramática y diálogos ─────────────────────
    palabras_id = dict(q("SELECT palabra, id FROM palabras"))
    # Mismas sílabas que usa construir_db.py para partir el pinyin.
    reales = {re.sub(r"[\d_]", "", s) for s in grabadas}
    validas = {s for s in silabas_validas(cedict) if s in reales} | {"r", "er", "n", "ng", "m"}
    tablas, problemas = camino.filas_del_camino(
        palabras_id, dict(q("SELECT caracter, id FROM caracteres")),
        lambda c, p: repartir_pinyin(c, p, validas), leer_tsv_simple)
    for p in problemas:
        error(p)
    for tabla, filas in tablas.items():
        if q(f"SELECT COUNT(*) FROM {tabla}")[0][0] != len(filas):
            error(f"La tabla {tabla} no coincide con sus archivos: vuelve a construir la base")
    fuera_de_hsk.clear()
    pinyin_de = dict(q("SELECT palabra, pinyin FROM palabras WHERE nivel_examen < 7"))
    otras = camino.otras_lecturas()
    dichas = [(f"Oración {oid} (unidad {unidad})", resto) for oid, unidad, *resto in
              q("SELECT id, unidad_id, chino, silabas, palabras, espanol, ingles FROM oraciones")]
    dichas += [(f"Frase {fid} del guion {guion}", resto) for fid, guion, *resto in
               q("SELECT id, guion_id, chino, silabas, palabras, espanol, ingles FROM guion_frases")]
    for donde, resto in dichas:
        revisar_oracion(donde, *resto)
        for p in json.loads(resto[2]):
            oficial_py = pinyin_de.get(p["chino"])
            if (oficial_py and oficial_py.lower().replace(" ", "") != p["pinyin"].lower()
                    and (p["chino"], p["pinyin"]) not in otras):
                error(f"{donde}: «{p['chino']}» dice «{p['pinyin']}» "
                      f"y en la lista es «{oficial_py}»")
    if fuera_de_hsk:
        aviso(f"El camino usa caracteres fuera de HSK: {''.join(sorted(fuera_de_hsk))}")
    sin_glosa = q("SELECT palabra FROM palabras WHERE nivel_examen < 7 AND "
                  "(COALESCE(breve_es, '') = '' OR COALESCE(breve_en, '') = '')")
    if sin_glosa:
        error(f"Palabras del camino sin glosa corta: {[p for (p,) in sin_glosa][:10]}")

    # 7 ter. Curvas de tono ────────────────────────────────────────────────
    malas = q("SELECT w.palabra FROM curvas c JOIN palabras w ON w.id = c.palabra_id "
              "WHERE length(c.puntos) != 20 OR w.audio = 0 OR length(w.palabra) > 2")
    if malas:
        error(f"Curvas de tono que no sirven: {[p for (p,) in malas][:10]}")
    for largo in (1, 2):
        for nivel in range(1, 8):
            n = q("SELECT count(*) FROM curvas c JOIN palabras w ON w.id = c.palabra_id "
                  f"WHERE length(w.palabra) = {largo} AND w.nivel_hsk <= {nivel}")[0][0]
            if n < 60:
                error(f"Solo {n} palabras de {largo} sílaba(s) con curva de tono hasta el nivel {nivel}")

    # 8. Versión ──────────────────────────────────────────────────────────
    version_db = q("SELECT valor FROM meta WHERE clave = 'version'")[0][0]
    texto = open(VERSION_DART, encoding="utf-8").read() if os.path.exists(VERSION_DART) else ""
    if f"'{version_db}'" not in texto:
        error("lib/datos/version_contenido.dart no coincide con la base (vuelve a correr construir_db.py)")

    # ── Resultado ────────────────────────────────────────────────────────
    total = q("SELECT count(*) FROM caracteres")[0][0]
    print(f"contenido.db versión {version_db}: {total} caracteres, "
          f"{len(en_db)} HSK, {con_ejemplo} con ejemplos, {3000 - len(sin_es)} con español, "
          f"{len(en_db_libros)} libros ({total_parrafos} párrafos, {total_preguntas} preguntas), "
          f"{total_palabras} palabras, {len(frases)} frases esenciales, "
          f"{len(tablas['unidades'])} unidades con {len(tablas['oraciones'])} oraciones")
    for a in avisos:
        print("  AVISO:", a)
    for e in errores:
        print("  ERROR:", e)
    if errores:
        print(f"✗ {len(errores)} errores")
        sys.exit(1)
    print("✓ La base cumple con todo lo revisado")


if __name__ == "__main__":
    main()
