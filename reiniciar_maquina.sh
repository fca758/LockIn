#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: reiniciar_maquina.sh <nombre_maquina> [zona]
Reinicia una VM (stop y start).
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[reiniciar_maquina] VM '$NOMBRE' no encontrada." >&2; exit 2; }
echo "[reiniciar_maquina] Parando $NOMBRE (zona $ZONA)..."
gcloud compute instances stop "$NOMBRE" --zone="$ZONA" --quiet
echo "[reiniciar_maquina] Arrancando $NOMBRE (zona $ZONA)..."
gcloud compute instances start "$NOMBRE" --zone="$ZONA" --quiet
echo "[reiniciar_maquina] Hecho."
