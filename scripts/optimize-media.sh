#!/usr/bin/env bash
# ============================================================
# AnimeDB · optimización de vídeo local
# ------------------------------------------------------------
# Reduce el bitrate de los MP4 almacenados en MEDIA_DIR para que
# la subida del servidor aguante más espectadores simultáneos.
#
# Por defecto solo simula: muestra qué archivos se optimizarían.
# Para aplicarlo de verdad:
#
#   sudo APPLY=1 ./scripts/optimize-media.sh
#
# Variables:
#   MEDIA_DIR    carpeta de medios (por defecto /srv/anime-platform/media)
#   VIDEO_KBPS   bitrate objetivo de vídeo en kbps (por defecto 2500)
#   AUDIO_KBPS   bitrate objetivo de audio en kbps (por defecto 128)
#   MAX_WIDTH    ancho máximo; conserva la proporción (por defecto 1920)
#   APPLY        1 para transcodificar y reemplazar; 0 solo simula
#   KEEP_BACKUP  1 para conservar el original como .pre-optimize
#   OWNER_UID / OWNER_GID  propietario final de los archivos (opcional)
#
# Requiere ffmpeg y ffprobe. Los archivos se reemplazan de forma
# atómica: primero se escribe un temporal y luego se renombra.
# ============================================================
set -euo pipefail

MEDIA_DIR="${MEDIA_DIR:-/srv/anime-platform/media}"
VIDEO_KBPS="${VIDEO_KBPS:-2500}"
AUDIO_KBPS="${AUDIO_KBPS:-128}"
MAX_WIDTH="${MAX_WIDTH:-1920}"
APPLY="${APPLY:-0}"
KEEP_BACKUP="${KEEP_BACKUP:-0}"

fail() {
  echo "Error: $*" >&2
  exit 1
}

command -v ffmpeg >/dev/null 2>&1 || fail "ffmpeg no está instalado"
command -v ffprobe >/dev/null 2>&1 || fail "ffprobe no está instalado"
[ -d "$MEDIA_DIR" ] || fail "no existe MEDIA_DIR=$MEDIA_DIR"

video_kbps() {
  ffprobe -v error -select_streams v:0 \
    -show_entries stream=bit_rate -of default=noprint_wrappers=1:nokey=1 \
    "$1" 2>/dev/null | head -n 1
}

duration_seconds() {
  ffprobe -v error -show_entries format=duration \
    -of default=noprint_wrappers=1:nokey=1 "$1" 2>/dev/null | head -n 1
}

human_mb() {
  awk -v bytes="$1" 'BEGIN { printf "%.1f MB", bytes / 1024 / 1024 }'
}

echo "AnimeDB · optimización de medios"
echo "  MEDIA_DIR : $MEDIA_DIR"
echo "  Objetivo  : ${VIDEO_KBPS} kbps vídeo + ${AUDIO_KBPS} kbps audio, máx ${MAX_WIDTH}px"
echo "  Modo      : $([ "$APPLY" = "1" ] && echo 'APLICAR' || echo 'simulación (APPLY=1 para aplicar)')"
echo

total=0
optimized=0

while IFS= read -r -d '' file; do
  total=$((total + 1))
  size=$(stat -c '%s' "$file" 2>/dev/null || echo 0)
  kbps=$(video_kbps "$file")

  if ! [[ "$kbps" =~ ^[0-9]+$ ]]; then
    echo "· Omitido (sin bitrate legible): $file"
    continue
  fi

  if [ "$kbps" -le "$VIDEO_KBPS" ]; then
    continue
  fi

  echo "→ $file"
  echo "  actual: ${kbps} kbps · $(human_mb "$size")"

  if [ "$APPLY" != "1" ]; then
    optimized=$((optimized + 1))
    continue
  fi

  tmp="${file}.optimize.tmp.mp4"
  backup="${file}.pre-optimize"

  ffmpeg -hide_banner -loglevel error -y -i "$file" \
    -map 0:v:0 -map 0:a? \
    -vf "scale='min(${MAX_WIDTH},iw)':-2" \
    -c:v libx264 -preset veryfast -profile:v high -level 4.1 \
    -b:v "${VIDEO_KBPS}k" -maxrate "$((VIDEO_KBPS * 11 / 10))k" \
    -bufsize "$((VIDEO_KBPS * 2))k" \
    -c:a aac -b:a "${AUDIO_KBPS}k" -ac 2 \
    -movflags +faststart \
    "$tmp"

  new_duration=$(duration_seconds "$tmp")
  old_duration=$(duration_seconds "$file")
  awk -v a="$new_duration" -v b="$old_duration" \
    'BEGIN { exit (a > 1 && b > 1 && a >= b * 0.98) ? 0 : 1 }' \
    || { rm -f "$tmp"; fail "la duración del resultado no coincide: $file"; }

  [ "$KEEP_BACKUP" = "1" ] && cp -p "$file" "$backup"
  chmod 644 "$tmp"
  mv -f "$tmp" "$file"

  if [ -n "${OWNER_UID:-}" ] && [ -n "${OWNER_GID:-}" ]; then
    chown "$OWNER_UID:$OWNER_GID" "$file"
  fi

  echo "  nuevo : ${VIDEO_KBPS} kbps · $(human_mb "$(stat -c '%s' "$file")")"
  optimized=$((optimized + 1))
done < <(find "$MEDIA_DIR" -type f -iname '*.mp4' -print0)

echo
echo "Revisados: $total · Optimizados: $optimized"
if [ "$APPLY" != "1" ] && [ "$optimized" -gt 0 ]; then
  echo "Nada se ha modificado. Ejecuta con APPLY=1 para aplicar los cambios."
fi
