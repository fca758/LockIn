#!/usr/bin/env bash
# raid_lvm_automatico.sh — monta RAID 1 + RAID 5 + LVM en una VM de GCP
#
# Uso:
#   ./raid_lvm_automatico.sh --help
#   ./raid_lvm_automatico.sh                          # DRY-RUN (no cambia nada)
#   ./raid_lvm_automatico.sh --apply                  # ejecuta
#   ./raid_lvm_automatico.sh --apply --cleanup        # borra todo lo creado
#
# Los valores por defecto son los del ejercicio B04 (LOGIN=ga110).
# Cámbialos con --flags o editando la sección "CONFIGURACIÓN" de abajo.
#
# EJEMPLOS:
#   # Ejercicio con otro login y discos de 20 GB:
#   ./raid_lvm_automatico.sh --apply --login juan --disk-size 20 --vm mi-vm
#
#   # Solo RAID 1 con 3 discos (sin RAID 5 ni LVM):
#   ./raid_lvm_automatico.sh --apply --raid5-disks "" --lvm-disks ""
#
#   # Solo LVM con 2 discos, sin RAID:
#   ./raid_lvm_automatico.sh --apply --raid1-disks "" --raid5-disks "" --lvm-disks "lv1,lv2"
#
#   # Limpiar con la misma configuración:
#   ./raid_lvm_automatico.sh --apply --cleanup

set -uo pipefail

########################################################################
# CONFIGURACIÓN — MODIFICAR AQUÍ (o usar las opciones de línea de comandos)
########################################################################
PROJECT="${PROJECT:-arso-lab-ga110-2}"
REGION="${REGION:-us-central1}"
ZONE="${ZONE:-us-central1-a}"
LOGIN="${LOGIN:-ga110}"
VM="${VM:-servidor-$LOGIN}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/ga110-ssh-key}"
SSH_USER="$LOGIN"

DISK_SIZE="${DISK_SIZE:-10}"          # GB por disco
DISK_TYPE="${DISK_TYPE:-pd-standard}"

# Nombres de discos (separados por comas; cadena vacía = no crear ese bloque)
RAID1_DISKS="${RAID1_DISKS:-raid1-a,raid1-b}"
RAID5_DISKS="${RAID5_DISKS:-raid5-a,raid5-b,raid5-c}"
LVM_DISKS="${LVM_DISKS:-lvm1}"

# Dispositivos md y puntos de montaje
MD1="${MD1:-/dev/md1}"
MD5="${MD5:-/dev/md5}"
MNT1="${MNT1:-/mnt/raid1}"
MNT5="${MNT5:-/mnt/raid5}"
MNT_LVM="${MNT_LVM:-/mnt/lvm}"

VG_NAME="${VG_NAME:-vgdatos}"
LV_NAME="${LV_NAME:-lvdatos}"
LV_SIZE="${LV_SIZE:-5}"               # GB iniciales; luego se amplía a todo el VG

# Red logicista para la demo de fallo (disco de reemplazo del RAID 5)
REPLICA_DISK="${REPLICA_DISKS:-raid5-repl}"

# Opciones de ejecución
APPLY=0
CLEANUP=0
SKIP_CREATE=0     # si la VM ya existe y no quieres crearla
AUTO_SSH=0        # si 1, intenta ejecutar la parte de la VM por SSH
########################################################################

usage() { sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --cleanup) CLEANUP=1; shift ;;
    --project) PROJECT="${2:-}"; shift 2 ;;
    --zone) ZONE="${2:-}"; shift 2 ;;
    --region) REGION="${2:-}"; shift 2 ;;
    --login) LOGIN="${2:-}"; SSH_USER="$LOGIN"; shift 2 ;;
    --vm) VM="${2:-}"; shift 2 ;;
    --ssh-key) SSH_KEY="${2:-}"; shift 2 ;;
    --disk-size) DISK_SIZE="${2:-}"; shift 2 ;;
    --disk-type) DISK_TYPE="${2:-}"; shift 2 ;;
    --raid1-disks) RAID1_DISKS="${2:-}"; shift 2 ;;
    --raid5-disks) RAID5_DISKS="${2:-}"; shift 2 ;;
    --lvm-disks) LVM_DISKS="${2:-}"; shift 2 ;;
    --repl-disk) REPLICA_DISK="${2:-}"; shift 2 ;;
    --md1) MD1="${2:-}"; shift 2 ;;
    --md5) MD5="${2:-}"; shift 2 ;;
    --mnt1) MNT1="${2:-}"; shift 2 ;;
    --mnt5) MNT5="${2:-}"; shift 2 ;;
    --mnt-lvm) MNT_LVM="${2:-}"; shift 2 ;;
    --vg) VG_NAME="${2:-}"; shift 2 ;;
    --lv) LV_NAME="${2:-}"; shift 2 ;;
    --lv-size) LV_SIZE="${2:-}"; shift 2 ;;
    --skip-create) SKIP_CREATE=1; shift ;;
    --auto-ssh) AUTO_SSH=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage; exit 2 ;;
  esac
done

gc() { gcloud --project="$PROJECT" --quiet "$@"; }

run() {
  if [[ $APPLY -eq 1 ]]; then
    echo "  + $*"
    "$@"
  else
    echo "  + [dry-run] $*"
  fi
}

run_sh() {  # ejecuta una línea en la VM por SSH
  local cmd="$1"
  if [[ $APPLY -eq 1 && $AUTO_SSH -eq 1 ]]; then
    echo "  + [vm] $cmd"
    ssh -o StrictHostKeyChecking=no -o ConnectTimeout=15 -i "$SSH_KEY" \
      "${SSH_USER}@${VM_IP:-}" -- "$cmd"
  else
    echo "  + [vm, dry-run] $cmd"
  fi
}

csv_to_array() { local s="$1"; [[ -z "$s" ]] && echo "" && return; echo "$s" | tr ',' ' '; }

read -r -a R1 <<< "$(csv_to_array "$RAID1_DISKS")"
read -r -a R5 <<< "$(csv_to_array "$RAID5_DISKS")"
read -r -a LV <<< "$(csv_to_array "$LVM_DISKS")"
ALL_DISKS=("${R1[@]}" "${R5[@]}" "${LV[@]}")
[[ -n "$REPLICA_DISK" ]] && ALL_DISKS+=("$REPLICA_DISK")

D1="${R1[0]-}"; D2="${R1[1]-}"
S1="${R5[0]-}"; S2="${R5[1]-}"; S3="${R5[2]-}"

echo "============================================================"
echo " RAID + LVM automático"
echo " Modo: $([[ $APPLY -eq 1 ]] && echo APLICAR || echo DRY-RUN)"
echo "============================================================"
echo "Proyecto : $PROJECT    Zona: $ZONE"
echo "VM       : $VM ($LOGIN)"
echo "Discos   : ${ALL_DISKS[*]}"
echo "RAID1    : ${R1[*]:-<desactivado>} -> $MD1 en $MNT1"
echo "RAID5    : ${R5[*]:-<desactivado>} -> $MD5 en $MNT5"
echo "LVM      : ${LV[*]:-<desactivado>} -> $VG_NAME/$LV_NAME en $MNT_LVM"
echo "Tamaño   : ${DISK_SIZE} GB ($DISK_TYPE)"
echo

if [[ $CLEANUP -eq 1 ]]; then
  echo "== LIMPIEZA =="
  for d in "${ALL_DISKS[@]}"; do
    [[ -n "$d" ]] && run gc compute instances detach-disk "$VM" --zone="$ZONE" --disk="$d"
  done
  [[ ${#ALL_DISKS[@]} -gt 0 ]] && run gc compute disks delete "${ALL_DISKS[@]}" --zone="$ZONE"
  echo "  NOTA: dentro de la VM, quita las líneas de $MNT1/$MNT5/$MNT_LVM de /etc/fstab"
  echo "        y los ARRAY de /etc/mdadm/mdadm.conf antes de borrar los discos."
  exit 0
fi

# ------------------------------------------------------------------ GCP
echo "[1] VM"
if [[ $SKIP_CREATE -eq 0 ]]; then
  run gc compute instances create "$VM" --zone="$ZONE" \
    --machine-type=e2-micro --image-family=debian-12 --image-project=debian-cloud \
    --boot-disk-size=10GB --boot-disk-type=pd-standard --tags=allow-ssh
else
  echo "  (omitida: --skip-create)"
fi

echo "[2] Crear discos"
for d in "${ALL_DISKS[@]}"; do
  [[ -n "$d" ]] && run gc compute disks create "$d" --zone="$ZONE" \
    --size="${DISK_SIZE}GB" --type="$DISK_TYPE"
done

echo "[3] Adjuntar discos"
for d in "${ALL_DISKS[@]}"; do
  [[ -n "$d" ]] && run gc compute instances attach-disk "$VM" --zone="$ZONE" \
    --disk="$d" --device-name="$d" --mode=rw
done

VM_IP=""
if [[ $APPLY -eq 1 ]]; then
  VM_IP=$(gc compute instances describe "$VM" --zone="$ZONE" \
    --format='get(networkInterfaces[0].accessConfigs[0].natIP)' 2>/dev/null)
  echo "IP de la VM: ${VM_IP:-<sin IP>}"
fi

# ------------------------------------------------------------------ VM
echo "[4] Dentro de la VM"
run_sh "sudo apt update -y && sudo apt install -y mdadm lvm2"

if [[ ${#R1[@]} -ge 2 ]]; then
  run_sh "sudo mdadm --create $MD1 --level=1 --raid-devices=2 /dev/disk/by-id/google-$D1 /dev/disk/by-id/google-$D2"
  run_sh "sudo mkfs.ext4 $MD1 && sudo mkdir -p $MNT1 && sudo mount $MD1 $MNT1 && sudo chown -R $LOGIN:$LOGIN $MNT1"
fi

if [[ ${#R5[@]} -ge 3 ]]; then
  run_sh "sudo mdadm --create $MD5 --level=5 --raid-devices=3 /dev/disk/by-id/google-$S1 /dev/disk/by-id/google-$S2 /dev/disk/by-id/google-$S3"
  run_sh "sudo mkfs.ext4 $MD5 && sudo mkdir -p $MNT5 && sudo mount $MD5 $MNT5 && sudo chown -R $LOGIN:$LOGIN $MNT5"
fi

if [[ ${#LV[@]} -ge 1 ]]; then
  LVDEV="/dev/disk/by-id/google-${LV[0]}"
  run_sh "sudo pvcreate $LVDEV && sudo vgcreate $VG_NAME $LVDEV && sudo lvcreate -n $LV_NAME -L ${LV_SIZE}G $VG_NAME"
  run_sh "sudo mkfs.ext4 /dev/$VG_NAME/$LV_NAME && sudo mkdir -p $MNT_LVM && sudo mount /dev/$VG_NAME/$LV_NAME $MNT_LVM && sudo chown -R $LOGIN:$LOGIN $MNT_LVM"
  echo "  NOTA: para ampliar usa siempre: sudo lvextend -l +100%FREE -r /dev/$VG_NAME/$LV_NAME"
fi

echo "[5] Persistencia"
run_sh "sudo mdadm --detail --scan | sudo tee -a /etc/mdadm/mdadm.conf && sudo update-initramfs -u"
run_sh "for m in $MD1 $MD5; do if [ -b \"\$m\" ]; then sudo blkid -s UUID -o value \"\$m\"; fi; done"
echo "  Copia los UUID anteriores en /etc/fstab con: UUID=xxx  <montaje>  ext4  defaults,nofail  0  2"
echo "  y valida con: sudo mount -a && findmnt --verify --verbose"

echo
echo "NOTA: con --auto-ssh se ejecuta la parte de la VM; sin él, este script imprime"
echo "      los comandos para que los pegues tú desde la consola web o Cloud Shell."
echo "============================================================"
