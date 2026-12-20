#!/usr/bin/env bash
# =====================================================================
# Práctica 7 ARSO — reparar el alias /dev/disk/by-id/google-voldocker-ga110
#
# Uso (DENTRO de la MV docker-ga110):
#   sudo bash arreglar-alias-voldocker.sh              # autodetecta el disco
#   sudo bash arreglar-alias-voldocker.sh /dev/sdb     # forzando la ruta
#
# Qué hace: NO formatea, NO monta, NO borra nada. Solo diagnóstico y
# creación del alias estable:
#   1) primero por la vía oficial de GCP (agente de invitado + udev)
#   2) si GCP no lo crea, con una regla udev local equivalente y persistente
# =====================================================================
set -u

NOMBRE="voldocker-ga110"
ALIAS="/dev/disk/by-id/google-${NOMBRE}"
REGLA="/etc/udev/rules.d/99-voldocker-ga110.rules"

rojo()  { printf '\033[31m%s\033[0m\n' "$*"; }
verde() { printf '\033[32m%s\033[0m\n' "$*"; }
info()  { printf '\n\033[36m=== %s ===\033[0m\n' "$*"; }

if [ "$(id -u)" -ne 0 ]; then
  rojo "Ejecútalo con sudo:  sudo bash $0"
  exit 1
fi

# ---------------------------------------------------------------------
# 0) Elegir el disco: argumento, o el único disco distinto del de arranque
# ---------------------------------------------------------------------
DISCO="${1:-}"

if [ -z "$DISCO" ]; then
  RAIZ_FUENTE="$(findmnt -no SOURCE / 2>/dev/null || echo /dev/sda1)"
  RAIZ_DISCO="/dev/$(lsblk -no PKNAME "$RAIZ_FUENTE" 2>/dev/null | head -1)"
  [ -b "$RAIZ_DISCO" ] || RAIZ_DISCO="/dev/sda"
  echo "Disco de arranque detectado: $RAIZ_DISCO"

  for d in /dev/sd? /dev/vd?; do
    [ -b "$d" ] || continue
    [ "$(readlink -f "$d")" = "$(readlink -f "$RAIZ_DISCO")" ] && continue
    DISCO="$d"
    break
  done
fi

if [ -z "$DISCO" ] || [ ! -b "$DISCO" ]; then
  rojo "No encuentro un disco adicional. Pásalo a mano: sudo bash $0 /dev/sdb"
  lsblk
  exit 1
fi

KERN="$(basename "$(readlink -f "$DISCO")")"

info "Disco elegido: $DISCO (kernel: $KERN)"
lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,UUID,SERIAL,MODEL "$DISCO"

FS_ACTUAL="$(lsblk -no FSTYPE "$DISCO" | head -1)"
if [ -n "$FS_ACTUAL" ]; then
  echo "Sistema de ficheros ya presente: $FS_ACTUAL (no se toca nada)"
fi

# ---------------------------------------------------------------------
# 1) Diagnóstico
# ---------------------------------------------------------------------
info "1) Diagnóstico (esto es lo que explica el problema)"
udevadm info --query=all --name="$DISCO" \
  | grep -E '^E: (ID_SERIAL|ID_SERIAL_SHORT|ID_PATH|ID_BUS|DEVTYPE|ID_FS_UUID)=' || \
  echo "  (sin propiedades SCSI: udev no ha leído el número de serie del disco)"

echo
echo "Enlaces by-id actuales:"
ls -l /dev/disk/by-id/ 2>/dev/null | sed 's/^/  /'

echo
echo "Agente de invitado de GCP:"
systemctl is-active google-guest-agent 2>/dev/null | sed 's/^/  estado: /'
dpkg -l google-guest-agent google-guest-configs 2>/dev/null \
  | awk '$1=="ii" {printf "  paquete instalado: %s %s\n", $2, $3}'

# ---------------------------------------------------------------------
# 2) Vía oficial: agente de GCP + re-enumeración del dispositivo
# ---------------------------------------------------------------------
info "2) Vía oficial de GCP (agente de invitado + udev)"

if ! dpkg -s google-guest-configs >/dev/null 2>&1; then
  echo "google-guest-configs no está instalado: lo instalo (contiene la regla udev de GCP)"
  DEBIAN_FRONTEND=noninteractive apt-get install -y google-guest-configs || \
    rojo "No se pudo instalar google-guest-configs (¿sin red?). Sigo con el paso 3."
fi

systemctl enable --now google-guest-agent >/dev/null 2>&1 || true
systemctl restart google-guest-agent >/dev/null 2>&1 || true
sleep 2

# Re-lee el número de serie del disco a nivel SCSI y vuelve a lanzar udev
if [ -w "/sys/block/$KERN/device/rescan" ]; then
  echo 1 > "/sys/block/$KERN/device/rescan" 2>/dev/null || true
fi
udevadm trigger --action=add --sysname-match="$KERN" 2>/dev/null || true
udevadm settle 2>/dev/null || true
sleep 1

if [ -e "$ALIAS" ]; then
  verde "RESUELTO por la vía oficial de GCP."
  ls -l "$ALIAS"
  exit 0
fi

echo "GCP sigue sin crear el alias. Paso al plan B (regla udev local)."

# ---------------------------------------------------------------------
# 3) Plan B: regla udev local, persistente y equivalente
# ---------------------------------------------------------------------
info "3) Plan B: regla udev local en $REGLA"

install -d -m 0755 /etc/udev/rules.d

SERIAL="$(udevadm info --query=property --name="$DISCO" | sed -n 's/^ID_SERIAL_SHORT=//p')"

if [ "$SERIAL" = "$NOMBRE" ]; then
  COINCIDENCIA="ENV{ID_SERIAL_SHORT}==\"$NOMBRE\""
  echo "Uso el número de serie ($SERIAL): la regla sobrevive aunque el disco cambie de sdX."
else
  COINCIDENCIA="KERNEL==\"$KERN\""
  echo "Este disco no expone número de serie; la regla se ancla a $KERN (suficiente aquí:"
  echo "el disco de arranque siempre es sda y este es el único disco adicional)."
fi

cat > "$REGLA" <<EOF
# Práctica 7 ARSO — alias estable para el volumen $NOMBRE
# Generado por scripts/arreglar-alias-voldocker.sh
# Equivale al enlace que crea google-guest-agent a partir de los metadatos.
SUBSYSTEM=="block", $COINCIDENCIA, ENV{DEVTYPE}=="disk", SYMLINK+="disk/by-id/google-$NOMBRE"
EOF

udevadm control --reload-rules 2>/dev/null || true
udevadm trigger --action=add --sysname-match="$KERN" 2>/dev/null || true
udevadm settle 2>/dev/null || true
sleep 1

# ---------------------------------------------------------------------
# 4) Verificación (que exista Y que apunte a este disco)
# ---------------------------------------------------------------------
info "4) Verificación"

if [ ! -e "$ALIAS" ]; then
  rojo "Sigue sin existir $ALIAS"
  rojo "Mándame la salida completa de este script y lo miramos."
  exit 1
fi

if [ "$(readlink -f "$ALIAS")" != "$(readlink -f "$DISCO")" ]; then
  rojo "OJO: $ALIAS apunta a $(readlink -f "$ALIAS"), no a $DISCO. Bórralo y avísame:"
  rojo "  sudo rm -f $ALIAS      # se recrea solo al hacer udevadm trigger"
  exit 1
fi

verde "OK: $ALIAS -> $(readlink -f "$ALIAS")"
ls -l "$ALIAS"

cat <<'FIN'

---------------------------------------------------------------------
Ya puedes seguir con la guía, §4.5.2 (formateo) en adelante:

  DISCO=/dev/disk/by-id/google-voldocker-ga110
  sudo file -s "$DISCO"          # debe decir: data
  sudo mkfs.ext4 -m 0 -L voldocker "$DISCO"
  sudo mkdir -p /home/ubuntu/ga110
  sudo mount "$DISCO" /home/ubuntu/ga110

Este script NO ha formateado ni montado nada.
---------------------------------------------------------------------
FIN
