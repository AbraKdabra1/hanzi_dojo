#!/bin/bash
# oir.sh <carpeta de wav> <salida sonidos> <salida letras> : pasa cada grabación
# por los dos modelos que trae la app (assets/oido). Se puede interrumpir.
# PROGRAMA es la carpeta de sherpa-onnx (la que tiene bin/).
O=$(cd "$(dirname "$0")/../../../assets/oido" && pwd); X=${PROGRAMA:?}/bin/sherpa-onnx.exe
touch "$2" "$3"; ls "$1" | grep '\.wav$' | while read -r f; do grep -qF "/$f" "$3" || echo "$1/$f"; done > "$3.lista"
split -l 60 "$3.lista" "$3.lote."
for l in "$3".lote.*; do [ -s "$l" ] || continue
  nice -n 10 "$X" --tokens="$O/sonidos_tokens.txt" --encoder="$O/sonidos_encoder.onnx" --decoder="$O/sonidos_decoder.onnx" --joiner="$O/sonidos_joiner.onnx" --num-threads=1 $(cat "$l") >> "$2" 2>&1 &
  nice -n 10 "$X" --tokens="$O/letras_tokens.txt" --zipformer2-ctc-model="$O/letras.onnx" --num-threads=1 $(cat "$l") >> "$3" 2>&1; wait; rm "$l"; done; rm -f "$3.lista" "$3".lote.*
