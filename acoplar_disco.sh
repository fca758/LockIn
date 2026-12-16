#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: acoplar_disco.sh <nombre_maquina> <nombre_disco> [zona]
Asocia un disco persistente a una VM.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
VM="$1"; DISCO="$2"; ZONA="${3:-}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($VM)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && ZONA="us-east1-b"
echo "[acoplar_disco] Acoplando $DISCO a $VM (zona $ZONA)..."
gcloud compute instances attach-disk "$VM" --disk="$DISCO" --device-name="$DISCO" --project="$PROJECT" --zone="$ZONA" --quiet
echo "[acoplar_disco] Hecho. Dentro de la VM aparecerá como /dev/disk/by-id/google-$DISCO"
