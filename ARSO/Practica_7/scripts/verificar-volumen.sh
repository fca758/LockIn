#!/usr/bin/env bash
# =====================================================================
# Práctica 7 ARSO — verificar el volumen voldocker-ga110 (solo lectura)
#
# Uso (DENTRO de la MV docker-ga110):
#   sudo bash verificar-volumen.sh
#
# No monta, no formatea, no escribe en /etc/fstab. Solo comprueba:
#   - alias /dev/disk/by-id/google-voldocker-ga110
#   - ext4 + etiqueta voldocker
#   - montaje activo en /home/ubuntu/ga110
#   - línea de /etc/fstab por UUID, con nofail, sin duplicados
#   - dueño ubuntu:ubuntu y escritura real como ubuntu
#   - swap de 2 GB
# Sale con código 0 si todo está bien; >0 = número de fallos.
# =====================================================================
set -u

MP="/home/ubuntu/ga110"
ALIAS="/dev/disk/by-id/google-voldocker-ga110"
FALLOS=0
AVISOS=0

verde() { printf '\033[32m[ OK ]\033[0m %s\n' "$*"; }
rojo()  { printf '\033[31m[FALLO]\033[0m %s\n' "$*"; FALLOS=$((FALLOS+1)); }
ambar() { printf '\033[33m[AVISO]\033[0m %s\n' "$*"; AVISOS=$((AVISOS+1)); }
titulo(){ printf '\n\033[36m--- %s ---\033[0m\n' "$*"; }

if [ "$(id -u)" -ne 0 ]; then
  echo "Ejecútalo con sudo:  sudo bash $0"
  exit 1
fi

titulo "1) Alias by-id del disco"
REAL_ALIAS=""
if [ -e "$ALIAS" ]; then
  REAL_ALIAS="$(readlink -f "$ALIAS")"
  verde "$ALIAS -> $REAL_ALIAS"
else
  ambar "no existe $ALIAS (no es bloqueante: el fstab usa UUID)"
  # intento localizar el disco por otro camino
  for d in /dev/sd? /dev/vd?; do
    [ -b "$d" ] || continue
    [ "$(lsblk -no LABEL "$d" 2>/dev/null | head -1)" = "voldocker" ] && REAL_ALIAS="$d"
  done
  [ -n "$REAL_ALIAS" ] && echo "        el disco con etiqueta voldocker es $REAL_ALIAS"
fi

titulo "2) Sistema de ficheros del disco"
DISCO="${REAL_ALIAS:-}"
if [ -z "$DISCO" ]; then
  for d in /dev/sd? /dev/vd?; do
    [ -b "$d" ] || continue
    [ "$(lsblk -no LABEL "$d" 2>/dev/null | head -1)" = "voldocker" ] && DISCO="$d"
  done
fi

if [ -z "$DISCO" ]; then
  rojo "no encuentro ningún disco con etiqueta 'voldocker' (¿se formateó?)"
else
  FSTYPE="$(lsblk -no FSTYPE "$DISCO" 2>/dev/null | head -1)"
  LABEL="$(lsblk -no LABEL "$DISCO" 2>/dev/null | head -1)"
  UUID_DISCO="$(blkid -s UUID -o value "$DISCO" 2>/dev/null || true)"
  if [ "$FSTYPE" = "ext4" ]; then
    verde "ext4 en $DISCO (etiqueta: ${LABEL:-ninguna})"
  else
    rojo "el disco $DISCO no es ext4 (FSTYPE='${FSTYPE:-vacío}')"
  fi
  [ "$LABEL" = "voldocker" ] || ambar "la etiqueta no es 'voldocker' (es '${LABEL:-ninguna}')"
  [ -n "$UUID_DISCO" ] && echo "        UUID: $UUID_DISCO" || rojo "el disco no tiene UUID"
fi

titulo "3) Montaje activo"
if findmnt -rn "$MP" >/dev/null 2>&1; then
  FUENTE_MONTAJE="$(findmnt -no SOURCE "$MP")"
  TIPO_MONTAJE="$(findmnt -no FSTYPE "$MP")"
  verde "$MP montado desde $FUENTE_MONTAJE ($TIPO_MONTAJE)"
  if [ -n "$DISCO" ] && [ -n "$UUID_DISCO" ] && \
     [ "$(blkid -s UUID -o value "$FUENTE_MONTAJE" 2>/dev/null || true)" != "$UUID_DISCO" ] && \
     [ "$(readlink -f "$FUENTE_MONTAJE")" != "$(readlink -f "$DISCO")" ]; then
    rojo "lo que está montado en $MP NO es el disco voldocker"
  fi
  echo "        espacio:"; df -h "$MP" | sed 's/^/        /'
else
  rojo "$MP no está montado"
fi

titulo "4) Línea de /etc/fstab"
LINEAS="$(grep -c "[[:space:]]$MP[[:space:]]" /etc/fstab 2>/dev/null || true)"
LINEAS="${LINEAS:-0}"
if [ "$LINEAS" -eq 0 ]; then
  rojo "no hay ninguna línea para $MP en /etc/fstab (no sería permanente)"
elif [ "$LINEAS" -gt 1 ]; then
  rojo "hay $LINEAS líneas para $MP en /etc/fstab (duplicadas: sobra al menos una)"
else
  verde "exactamente 1 línea para $MP"
fi

LINEA="$(grep "[[:space:]]$MP[[:space:]]" /etc/fstab 2>/dev/null | head -1)"
if [ -n "$LINEA" ]; then
  echo "        $LINEA"
  case "$LINEA" in
    UUID=*) verde "usa UUID (correcto)" ;;
    *)      rojo "no usa UUID: si el disco cambia de /dev/sdX, el arranque falla" ;;
  esac
  case "$LINEA" in
    *nofail*) verde "tiene nofail (la MV arranca aunque falte el disco)" ;;
    *)        rojo "le falta nofail: si el disco no está adjunto, la MV puede no arrancar" ;;
  esac
  UUID_FSTAB="$(printf '%s' "$LINEA" | sed -n 's/^UUID=\([^[:space:]]*\).*/\1/p')"
  if [ -n "$UUID_FSTAB" ] && [ -n "${UUID_DISCO:-}" ]; then
    if [ "$UUID_FSTAB" = "$UUID_DISCO" ]; then
      verde "el UUID del fstab coincide con el del disco"
    else
      rojo "el UUID del fstab ($UUID_FSTAB) NO coincide con el del disco ($UUID_DISCO)"
    fi
  fi
else
  echo "        (sin línea)"
fi

titulo "5) Dueño y escritura real como ubuntu"
if [ -d "$MP" ]; then
  PROPIETARIO="$(stat -c '%U:%G' "$MP")"
  if [ "$PROPIETARIO" = "ubuntu:ubuntu" ]; then
    verde "dueño de $MP: ubuntu:ubuntu"
  else
    rojo "dueño de $MP: $PROPIETARIO (debería ser ubuntu:ubuntu)"
  fi

  if findmnt -rn "$MP" >/dev/null 2>&1; then
    PRUEBA="$MP/.prueba-$$.txt"
    if runuser -u ubuntu -- sh -c "printf ok > '$PRUEBA'" 2>/dev/null; then
      rm -f "$PRUEBA"
      verde "ubuntu puede escribir en el volumen"
    else
      rojo "ubuntu NO puede escribir en el volumen"
    fi
  fi
else
  rojo "no existe el directorio $MP"
fi

titulo "6) Swap (para el bloque 5)"
if swapon --show 2>/dev/null | grep -q '/swapfile'; then
  verde "swapfile activo: $(swapon --show=size --noheadings 2>/dev/null | head -1)"
else
  ambar "no hay swapfile activo (Tomcat+WordPress+MariaDB en 1 GB de RAM lo van a necesitar)"
fi

titulo "Resumen"
echo "Fallos: $FALLOS    Avisos: $AVISOS"
if [ "$FALLOS" -eq 0 ]; then
  verde "El volumen está formateado, montado y preparado para ser permanente."
  echo
  echo "Para cerrar la prueba de persistencia (lo que va en el vídeo):"
  echo "  sudo reboot"
  echo "  # tras ~40 s, vuelve a entrar y repite este script"
  echo
  echo "IMPORTANTE: 'permanente' se demuestra DESPUÉS del reboot. Si ahora todo está OK"
  echo "y tras reiniciar también, ya está."
else
  printf '\033[31m%s\033[0m\n' "Hay $FALLOS problema(s). Repasa las líneas marcadas arriba."
fi
exit "$FALLOS"
