#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: crear_ubuntu_docker.sh <nombre_maquina> [zona]

Crea una VM Ubuntu 22.04 LTS con Docker y docker-compose instalados.
- Zona por defecto: us-east1-b
- Tag de red: docker-vm

Variables opcionales:
  PROJECT       Proyecto GCP (por defecto: fca758)
  MACHINE_TYPE  Tipo de máquina (por defecto: e2-micro)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]]; then
  usage
  exit $(( $# < 1 ? 1 : 0 ))
fi

NOMBRE="$1"
ZONA="${2:-us-east1-b}"
PROJECT="${PROJECT:-fca758}"
MACHINE_TYPE="${MACHINE_TYPE:-e2-micro}"

STARTUP='#!/bin/bash
set -euxo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io docker-compose curl ca-certificates
systemctl enable --now docker
usermod -aG docker ubuntu || true
docker --version || true
docker-compose --version || true
'

echo "[crear_ubuntu_docker] Creando VM $NOMBRE (Ubuntu 22.04 + Docker) en $ZONA ($PROJECT)..."
gcloud compute instances create "$NOMBRE" \
  --project="$PROJECT" --zone="$ZONA" \
  --machine-type="$MACHINE_TYPE" \
  --image-family=ubuntu-2204-lts --image-project=ubuntu-os-cloud \
  --boot-disk-size=10GB --boot-disk-type=pd-standard \
  --tags=docker-vm \
  --metadata=startup-script="$STARTUP" \
  --quiet

IP="$(gcloud compute instances describe "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"
echo "[crear_ubuntu_docker] Lista. IP externa: ${IP:-<sin IP externa>}"
echo "[crear_ubuntu_docker] Comprueba en unos minutos: gcloud compute ssh $NOMBRE --zone=$ZONA --project=$PROJECT --command='docker --version'"
