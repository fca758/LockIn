#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: montar_raid10.sh <maquina> <punto_montaje> <disco1> <disco2> <disco3> <disco4> [zona]

Monta un RAID 10 (mdadm) en una VM de GCP usando 4 discos ya creados.
- Los discos deben existir (mismo proyecto). Si no están acoplados a la VM, se acoplan.
- Crea /dev/md0 (ext4), monta en <punto_montaje> y lo deja persistente (mdadm.conf + fstab).

Variables opcionales:
  PROJECT   Proyecto GCP (por defecto: fca758)

Ejemplo:
  montar_raid10.sh servidor-fca758 /mnt/raid10 vol1 vol2 vol3 vol4 us-east1-b
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 6 ]]; then
  usage
  exit $(( $# < 6 ? 1 : 0 ))
fi

VM="$1"
PUNTO="$2"
DISCO1="$3"
DISCO2="$4"
DISCO3="$5"
DISCO4="$6"
ZONA="${7:-}"
PROJECT="${PROJECT:-fca758}"
DISCOS=("$DISCO1" "$DISCO2" "$DISCO3" "$DISCO4")

if [[ -z "$ZONA" ]]; then
  ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($VM)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
fi
if [[ -z "$ZONA" ]]; then
  echo "[montar_raid10] No se encontró la VM '$VM' en el proyecto $PROJECT." >&2
  exit 2
fi

echo "[montar_raid10] VM=$VM zona=$ZONA proyecto=$PROJECT RAID=10 punto=$PUNTO"
echo "[montar_raid10] Discos: ${DISCOS[*]}"

for D in "${DISCOS[@]}"; do
  if ! gcloud compute disks describe "$D" --project="$PROJECT" --zone="$ZONA" >/dev/null 2>&1; then
    echo "[montar_raid10] El disco '$D' no existe en $PROJECT/$ZONA." >&2
    exit 2
  fi
  USERS="$(gcloud compute disks describe "$D" --project="$PROJECT" --zone="$ZONA" --format='value(users)' | tr -d '[:space:]')"
  if [[ -z "$USERS" ]]; then
    echo "[montar_raid10] Acoplando $D a $VM..."
    gcloud compute instances attach-disk "$VM" --disk="$D" --device-name="$D" --project="$PROJECT" --zone="$ZONA" --quiet
  elif [[ "$USERS" == *"/instances/$VM" ]]; then
    echo "[montar_raid10] $D ya está acoplado a $VM."
  else
    echo "[montar_raid10] El disco '$D' está acoplado a otra VM: $USERS" >&2
    exit 2
  fi
done

DEVS=()
for D in "${DISCOS[@]}"; do DEVS+=("/dev/disk/by-id/google-$D"); done
DEVS_STR="${DEVS[*]}"

echo "[montar_raid10] Creando RAID 10 en la VM (mdadm)..."
gcloud compute ssh "$VM" --project="$PROJECT" --zone="$ZONA" --command "
set -euo pipefail
DISCOS=($DEVS_STR)
PUNTO='$PUNTO'
for d in \"\${DISCOS[@]}\"; do
  echo '[remote] esperando disco' \"\$d\"
  for i in \$(seq 1 30); do [ -e \"\$d\" ] && break; sleep 1; done
  [ -e \"\$d\" ] || { echo '[remote] no aparece el disco' \"\$d\" >&2; exit 3; }
done
if [ -e /dev/md0 ]; then
  echo '[remote] /dev/md0 ya existe. Aborto para no destruir datos.' >&2
  sudo mdadm --detail /dev/md0 || true
  exit 4
fi
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update
sudo apt-get install -y mdadm
sudo mdadm --create /dev/md0 --level=10 --raid-devices=4 \"\${DISCOS[@]}\"
sudo mkfs.ext4 -F /dev/md0
sudo mkdir -p \"\$PUNTO\"
sudo mount /dev/md0 \"\$PUNTO\"
UUID=\$(sudo blkid -s UUID -o value /dev/md0)
echo '[remote] UUID='$UUID
SCAN=\$(sudo mdadm --detail --scan | grep '/dev/md0' || true)
if [ -n \"\$SCAN\" ]; then
  sudo mkdir -p /etc/mdadm
  sudo touch /etc/mdadm/mdadm.conf
  grep -q \"\$UUID\" /etc/mdadm/mdadm.conf || echo \"\$SCAN\" | sudo tee -a /etc/mdadm/mdadm.conf >/dev/null
fi
grep -q \"\$UUID\" /etc/fstab || echo \"UUID=\$UUID \$PUNTO ext4 defaults,nofail 0 2\" | sudo tee -a /etc/fstab >/dev/null
sudo update-initramfs -u || true
echo '[remote] --- /proc/mdstat ---'
cat /proc/mdstat
echo '[remote] --- mdadm detail ---'
sudo mdadm --detail /dev/md0
echo '[remote] --- mount ---'
df -h \"\$PUNTO\"
"

echo "[montar_raid10] RAID 10 montado en $VM:$PUNTO"
