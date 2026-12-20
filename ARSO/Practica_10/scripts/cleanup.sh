#!/usr/bin/env bash
# ============================================================================
# cleanup.sh — borra TODOS los recursos de la Práctica 10 (excepto los que
#               se eliminan a mano en Elastic Cloud / Marketplace)
# ============================================================================
# Ejecutar en tu equipo local, con gcloud autenticado como ga110 y la VM
# terraform-ga110 ENCENDIDA (el estado de Terraform vive dentro de la VM).
#
#   ./scripts/cleanup.sh
#
# Orden importante: Kubernetes -> Terraform (clúster) -> VM -> service
# accounts -> metadatos SSH. Si se borra la VM antes de 'terraform destroy',
# el tfstate se pierde y el clúster queda huérfano.
# ============================================================================
set -uo pipefail

PROJECT="${PROJECT:-$(gcloud config get-value project 2>/dev/null)}"
ZONE="${ZONE:-us-central1-a}"
REGION="${REGION:-us-central1}"
VM="${VM:-terraform-ga110}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/ga110-ssh-key}"
TF_SA="${TF_SA:-tf-ga110@${PROJECT}.iam.gserviceaccount.com}"
GKE_SA="${GKE_SA:-gke-ga110@${PROJECT}.iam.gserviceaccount.com}"
K8S_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/k8s"

confirmar() {
  local msg="$1"
  read -r -p "${msg} [s/N] " resp
  [[ "${resp}" =~ ^[sS]$ ]]
}

echo "Proyecto: ${PROJECT}   Zona: ${ZONE}   VM: ${VM}"
echo

# ---------------------------------------------------------------------------
# 1. Recursos de Kubernetes
# ---------------------------------------------------------------------------
if confirmar "¿Borrar los objetos de Kubernetes (Apache, Logstash, configmaps)?"; then
  if kubectl get ns default >/dev/null 2>&1; then
    kubectl delete -f "${K8S_DIR}/apache-logstash-ga110.yaml" --ignore-not-found 2>/dev/null
    kubectl delete -f "${K8S_DIR}/apache-ga110.yaml" --ignore-not-found 2>/dev/null
    kubectl delete configmap elastic-config-ga110 --ignore-not-found 2>/dev/null
    kubectl delete secret elastic-credentials-ga110 --ignore-not-found 2>/dev/null
    echo "[ok] Objetos de Kubernetes borrados."
  else
    echo "[i] kubectl no tiene contexto válido; se omite."
  fi
fi

# ---------------------------------------------------------------------------
# 2. Clúster GKE mediante Terraform (dentro de la VM, donde está el tfstate)
# ---------------------------------------------------------------------------
VM_IP="$(gcloud compute instances describe "${VM}" --zone="${ZONE}" \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)' 2>/dev/null || true)"

if [[ -n "${VM_IP}" ]] && confirmar "¿Ejecutar 'terraform destroy' dentro de ${VM} (${VM_IP})?"; then
  ssh -i "${SSH_KEY}" -o StrictHostKeyChecking=no "ga110@${VM_IP}" \
    'cd ~/terraform && terraform destroy -auto-approve' \
    && echo "[ok] terraform destroy completado."
else
  echo "[!] Sin IP o cancelado: revisa a mano si queda el clúster ga110-cluster."
fi

# ---------------------------------------------------------------------------
# 3. Máquina virtual terraform-ga110 (y su disco)
# ---------------------------------------------------------------------------
if confirmar "¿Borrar la MV ${VM} y su disco?"; then
  gcloud compute instances delete "${VM}" --zone="${ZONE}" --quiet \
    && echo "[ok] MV borrada."
fi

# ---------------------------------------------------------------------------
# 4. Service accounts
# ---------------------------------------------------------------------------
if confirmar "¿Borrar las service accounts tf-ga110 y gke-ga110?"; then
  gcloud iam service-accounts delete "${TF_SA}" --quiet 2>/dev/null && echo "[ok] ${TF_SA}"
  gcloud iam service-accounts delete "${GKE_SA}" --quiet 2>/dev/null && echo "[ok] ${GKE_SA}"
fi

# ---------------------------------------------------------------------------
# 5. Claves SSH del proyecto
# ---------------------------------------------------------------------------
if confirmar "¿Eliminar el metadato ssh-keys del proyecto (claves ga110/ansible)?"; then
  gcloud compute project-info remove-metadata --keys=ssh-keys 2>/dev/null \
    && echo "[ok] Metadato ssh-keys eliminado."
fi

# ---------------------------------------------------------------------------
# 6. Comprobación final: no debe quedar nada facturable
# ---------------------------------------------------------------------------
echo
echo "================= COMPROBACIÓN FINAL ================="
echo "-- Instancias --"; gcloud compute instances list --zones="${ZONE}"
echo "-- Clústeres --";  gcloud container clusters list --zone="${ZONE}"
echo "-- Discos --";     gcloud compute disks list --zones="${ZONE}"
echo "-- IPs --";        gcloud compute addresses list --regions="${REGION}"
echo "-- SAs --";        gcloud iam service-accounts list --filter="email~ga110"
echo "====================================================="
echo
echo "PENDIENTE A MANO (no se puede automatizar desde aquí):"
echo "  1) Elastic Cloud: https://cloud.elastic.co -> Deployment 'Elastic_Cloud-ga110'"
echo "     -> Manage -> Delete deployment (y borra la organización si lo deseas)."
echo "  2) GCP Marketplace: Consola -> Facturación -> Suscripciones/Planes"
echo "     (o Marketplace -> Gestionar) -> cancelar la suscripción de Elastic Cloud."
echo "  3) Kibana/Fleet: si vas a reutilizar la cuenta, elimina la política de"
echo "     agente 'ga110-system' y el agente obsoleto (opcional)."
