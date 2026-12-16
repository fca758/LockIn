#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: ip_maquina.sh <nombre_maquina> [zona]
Muestra IP interna y externa de una VM.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[ip_maquina] VM '$NOMBRE' no encontrada." >&2; exit 2; }
INTERNA="$(gcloud compute instances describe "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --format='get(networkInterfaces[0].networkIP)')"
EXTERNA="$(gcloud compute instances describe "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"
echo "[ip_maquina] $NOMBRE (zona $ZONA)"
echo "  interna: ${INTERNA:-<none>}"
echo "  externa: ${EXTERNA:-<none>}"
