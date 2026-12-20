#!/usr/bin/env bash
# =====================================================================
# Práctica 7 ARSO — prepara el almacenamiento compartido en TODOS los nodos
#
# Se ejecuta EN docker-ga110 (no en los nodos):
#   ~/ga110/scripts/preparar-sshfs.sh
#
# Hace, por cada nodo:
#   1) genera su par de claves (id_rsa: el nombre que espera el plugin)
#   2) autoriza la pública en docker-ga110
#   3) comprueba que el nodo entra sin contraseña (lo necesita SSHFS)
#   4) instala el plugin vieux/sshfs
#   5) pre-siembra known_hosts de root (el plugin corre como root)
#   6) crea el volumen sshvolumen-ga110 apuntando al directorio compartido
#
# Variables opcionales: TF_DIR, PEM, VOL_NAME, REMOTE_DIR
# =====================================================================
set -euo pipefail

TF_DIR="${TF_DIR:-$HOME/ga110/Terraform}"
PEM="${PEM:-$HOME/.ssh/usuario-ubuntu-ga110.pem}"
REMOTE_USER="ubuntu"
REMOTE_DIR="${REMOTE_DIR:-/home/ubuntu/ga110}"
VOL_NAME="${VOL_NAME:-sshvolumen-ga110}"

command -v jq >/dev/null 2>&1 || { echo "Falta jq (sudo apt install jq)"; exit 1; }
[ -f "$PEM" ] || { echo "No existe la clave $PEM"; exit 1; }

# IP interna de docker-ga110: es la que usará el sshcmd.
IP_DOCKER="$(hostname -I | awk '{print $1}')"
echo "== docker-ga110, IP interna: $IP_DOCKER"
echo "== directorio compartido:    $REMOTE_DIR"
echo

# Nodos e IP externas, leídos del state de Terraform.
mapfile -t FILAS < <(cd "$TF_DIR" && terraform output -json nodos | jq -r 'to_entries[] | "\(.key)\t\(.value.externa)"')

[ "${#FILAS[@]}" -gt 0 ] || { echo "Terraform no devuelve nodos. ¿Hiciste terraform apply?"; exit 1; }

for fila in "${FILAS[@]}"; do
  NOMBRE="${fila%%$'\t'*}"
  IP="${fila##*$'\t'}"
  echo "=== $NOMBRE ($IP) =============================================="

  SSH=(ssh -i "$PEM" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 "${REMOTE_USER}@${IP}")

  echo "-- 1/6 clave propia del nodo (id_rsa)"
  "${SSH[@]}" 'test -f ~/.ssh/id_rsa || ssh-keygen -t rsa -b 3072 -f ~/.ssh/id_rsa -N "" -q'

  echo "-- 2/6 autorizar la clave del nodo en docker-ga110"
  PUB="$("${SSH[@]}" 'cat ~/.ssh/id_rsa.pub')"
  touch "$HOME/.ssh/authorized_keys"
  chmod 600 "$HOME/.ssh/authorized_keys"
  grep -qxF "$PUB" "$HOME/.ssh/authorized_keys" || echo "$PUB" >> "$HOME/.ssh/authorized_keys"

  echo "-- 3/6 prueba de acceso del nodo a docker-ga110"
  "${SSH[@]}" "ssh -o StrictHostKeyChecking=accept-new -o BatchMode=yes ${REMOTE_USER}@${IP_DOCKER} hostname"

  echo "-- 4/6 plugin vieux/sshfs"
  "${SSH[@]}" 'sudo docker plugin ls --format "{{.Name}}" | grep -q "^vieux/sshfs" || \
               sudo docker plugin install --grant-all-permissions vieux/sshfs sshkey.source=/home/ubuntu/.ssh'

  echo "-- 5/6 known_hosts de root (el plugin corre como root)"
  "${SSH[@]}" "sudo ssh -o StrictHostKeyChecking=accept-new -i /home/ubuntu/.ssh/id_rsa ${REMOTE_USER}@${IP_DOCKER} true"

  echo "-- 6/6 volumen ${VOL_NAME}"
  "${SSH[@]}" "sudo docker volume inspect ${VOL_NAME} >/dev/null 2>&1 || \
               sudo docker volume create -d vieux/sshfs \
                 -o sshcmd=${REMOTE_USER}@${IP_DOCKER}:${REMOTE_DIR} \
                 -o sshkey.source=/home/ubuntu/.ssh \
                 -o allow_other \
                 ${VOL_NAME}"

  echo "-- prueba: leer el volumen desde un contenedor"
  "${SSH[@]}" "sudo docker run --rm -v ${VOL_NAME}:/datos alpine ls /datos"

  echo
done

echo "Listo. Verifica en cada nodo:  sudo docker plugin ls && sudo docker volume ls"
