#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: desacoplar_disco.sh <nombre_maquina> <nombre_disco> [zona]
Desasocia un disco persistente de una VM.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
VM="$1"; DISCO="$2"; ZONA="${3:-}";
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --filter="name=($VM)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && ZONA="europe-southwest1-b"
echo "[desacoplar_disco] Desacoplando $DISCO de $VM (zona $ZONA)..."
gcloud compute instances detach-disk "$VM" --disk="$DISCO" --zone="$ZONA" --quiet
echo "[desacoplar_disco] Hecho."
