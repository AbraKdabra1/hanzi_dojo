# La voz de las oraciones

Las oraciones del camino (HSK 1 a 6) vienen grabadas de corrido en
`assets/audio/oraciones/`.
No las dice una persona: es una voz sintética,
[Kokoro-82M v1.1](https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh) (Apache
2.0), con [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx).

| Voz | Quién | Cómo |
| --- | --- | --- |
| `mujer` | 安安, periodistas y empleadas | voz 14 |
| `muchacha` | 服务员 | la 14 × 1.06 |
| `nino` | 弟弟 | la 14 × 1.12 |
| `maestra` | 李老师, 妈妈 y las doctoras | la 14 × 0.93 |
| `senora` | 阿姨 y 姥姥 | la 14 × 0.88 |
| `hombre` | 小高 | voz 60 |
| `joven` | 小王 y los guías | la 60 × 1.1 |
| `grave` | 大卫, 经理, 医生, 爸爸 y otros señores | la 60 × 0.92 |
| `mayor` | 大爷 | la 60 × 0.86 |

El número es cuánto sube o baja de tono. Los ejemplos, que no los dice nadie,
alternan `mujer` y `hombre`; cada lectura lleva una sola voz de principio a fin.
El reparto está en `lista.pl`, que se detiene si en una unidad dos personajes
sonarían igual.

Kokoro lee mal algunos caracteres (en 太长了 decía «zhǎng»), así que no se le da
el texto: se le dicta, sílaba por sílaba, el pinyin de la app con sus cambios de
tono (不, 一, dos terceros seguidos) y la «r» de 哪儿.

## Volver a grabarlas

Hace falta cuando se corrige una oración o su pinyin (lo avisa
`test/oraciones_grabadas_test.dart`). En Windows, con Git Bash y sin instalar
nada. Fuera del proyecto, en una carpeta de trabajo con:

- `kokoro/`: el modelo `kokoro-multi-lang-v1_1` de sherpa-onnx (365 MB).
- `programa/`: sherpa-onnx para Windows, `win-x64-shared-MT-Release`.

```bash
P=/ruta/al/proyecto; T="C:/ruta/de/trabajo"; cd "$T"; mkdir -p wav opus
CSC=/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe
V=$P/herramientas_datos/voz; cp $V/*.cs $V/convertir.html .
$CSC -nologo -platform:x64 -out:hablar.exe Hablar.cs
$CSC -nologo -platform:x64 -out:servidor.exe Servidor.cs

# 1. Qué se graba y con qué voz
sqlite3 -separator $'\t' $P/assets/db/contenido.db "SELECT id, unidad_id, lectura, coalesce(quien,''), chino, silabas, palabras FROM oraciones WHERE unidad_id BETWEEN 100 AND 699 ORDER BY id" > oraciones.tsv
perl $V/lista.pl oraciones.tsv > lista.tsv
# 2. Del pinyin a los sonidos de Kokoro. La velocidad es 0.9; las voces que
#    luego cambian de tono la compensan (0.9 entre su número, ver convertir.html)
perl $V/dictado.pl lista.tsv "mujer=14:0.9,muchacha=14:0.849,nino=14:0.804,maestra=14:0.968,senora=14:1.023,hombre=60:0.9,joven=60:0.818,grave=60:0.978,mayor=60:1.047" lexico.txt dictado.tsv
# 3. Grabar y comprobar. Todo son unas 3 horas; se puede interrumpir: lo que ya
#    está en wav/ se lo salta. Para corregir unas cuantas, dejar solo sus
#    renglones en dictado.tsv. Va igual de rápido uno solo que varios a la vez
#    (HILOS=2 y el dictado en partes).
DETALLE=1 ./hablar.exe "$T/programa/lib" "$T/kokoro" "$T/lexico.txt" "$T/dictado.tsv" "$T/wav" > registro.txt 2>&1
perl $V/comprobar.pl kokoro/tokens.txt lexico.txt lista.tsv dictado.tsv wav registro.txt
# 4. Volumen y Opus: abrir http://localhost:8737/convertir.html en Edge o Chrome
#    y tocar «Convertir todo»
./servidor.exe 8737 "$T" "$T/opus"
# 5. A la app
perl $V/guardar.pl lista.tsv opus $P
```
