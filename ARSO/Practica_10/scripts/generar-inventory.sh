#!/usr/bin/env bash
# ============================================================================
# generar-inventory.sh — genera el inventory.ini de Ansible con las MVs
# (nodos) reales del clúster GKE ga110-cluster.
# ============================================================================
# Uso (en tu equipo local, con gcloud autenticado como ga110):
#
#   ./scripts/generar-inventory.sh > /tmp/inventory.ini
#   scp -i ~/.ssh/ga110-ssh-key /tmp/inventory.ini \
#       ga110@$(gcloud compute instances describe terraform-ga110 \
#                --zone=us-central1-a \
#                --format='value(networkInterfaces[0].accessConfigs[0].natIP)'):/home/ga110/ansible/inventory.ini
#
# Variables opcionales:
#   PROJECT=...   (por defecto, el proyecto activo de gcloud)
#   ZONE=...      (por defecto us-central1-a)
#   CLUSTER=...   (por defecto ga110-cluster)
#   SSH_USER=...  (por defecto ansible)
#   SSH_KEY=...   (ruta DENTRO de la MV; por defecto /home/ga110/.ssh/ansible-p10)
# ============================================================================
set -euo pipefail

PROJECT="${PROJECT:-$(gcloud config get-value project 2>/dev/null)}"
ZONE="${ZONE:-us-central1-a}"
CLUSTER="${CLUSTER:-ga110-cluster}"
SSH_USER="${SSH_USER:-ansible}"
# OJO: esta ruta se interpreta DENTRO de la MV terraform-ga110, que es donde
# corre Ansible y donde copias la clave privada (~/.ssh/ansible-p10).
SSH_KEY="${SSH_KEY:-/home/ga110/.ssh/ansible-p10}"

if [[ -z "${PROJECT}" || "${PROJECT}" == "(unset)" ]]; then
  echo "ERROR: no hay proyecto activo en gcloud. Ejecuta: gcloud config set project <ID>" >&2
  exit 1
fi

mapfile -t NODOS < <(
  gcloud compute instances list \
    --project="${PROJECT}" \
    --zones="${ZONE}" \
    --filter="name~^gke-${CLUSTER}- AND status=RUNNING" \
    --format="value(name,networkInterfaces[0].networkIP)" \
    | sort
)

if [[ ${#NODOS[@]} -eq 0 ]]; then
  echo "ERROR: no se ha encontrado ningún nodo gke-${CLUSTER}-* en ${ZONE}." >&2
  echo "       ¿Está el clúster creado con 'terraform apply'?" >&2
  exit 1
fi

# Cabecera (a stderr, para no contaminar la redirección a inventory.ini)
echo "[i] Proyecto ${PROJECT} · ${#NODOS[@]} nodos encontrados en ${ZONE}" >&2

echo "[web]"
for linea in "${NODOS[@]}"; do
  read -r nombre ip <<<"${linea}"
  printf '%-45s ansible_host=%s\n' "${nombre}" "${ip}"
done

cat <<EOF

[web:vars]
ansible_user=${SSH_USER}
ansible_ssh_private_key_file=${SSH_KEY}
ansible_python_interpreter=/usr/bin/python3
ansible_ssh_common_args=-o StrictHostKeyChecking=no
EOF
