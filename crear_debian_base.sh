#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: crear_debian_base.sh <nombre_maquina> [zona]
Crea una VM Debian 12 limpia. PROJECT/MACHINE_TYPE opcionales (def: fca758/e2-micro).
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-us-east1-b}"; PROJECT="${PROJECT:-fca758}"; MACHINE_TYPE="${MACHINE_TYPE:-e2-micro}"
echo "[crear_debian_base] Creando $NOMBRE en $ZONA ($PROJECT)..."
gcloud compute instances create "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --machine-type="$MACHINE_TYPE" \
  --image-family=debian-12 --image-project=debian-cloud --boot-disk-size=10GB --boot-disk-type=pd-standard --quiet
IP="$(gcloud compute instances describe "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"
echo "[crear_debian_base] IP externa: ${IP:-<sin IP externa>}"
