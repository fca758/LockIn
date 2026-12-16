#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: desacoplar_disco.sh <nombre_maquina> <nombre_disco> [zona]
Desasocia un disco persistente de una VM.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
VM="$1"; DISCO="$2"; ZONA="${3:-}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($VM)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && ZONA="us-east1-b"
echo "[desacoplar_disco] Desacoplando $DISCO de $VM (zona $ZONA)..."
gcloud compute instances detach-disk "$VM" --disk="$DISCO" --project="$PROJECT" --zone="$ZONA" --quiet
echo "[desacoplar_disco] Hecho."
