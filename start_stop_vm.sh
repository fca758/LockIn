#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: start_stop_vm.sh <start|stop> <nombre_maquina> [zona]
Enciende o apaga una VM.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
ACCION="$1"; NOMBRE="$2"; ZONA="${3:-}"; PROJECT="${PROJECT:-fca758}"
[[ "$ACCION" != "start" && "$ACCION" != "stop" ]] && { echo "[start_stop_vm] Acción debe ser start o stop." >&2; exit 1; }
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[start_stop_vm] VM '$NOMBRE' no encontrada." >&2; exit 2; }
echo "[start_stop_vm] $ACCION $NOMBRE (zona $ZONA, proyecto $PROJECT)..."
gcloud compute instances "$ACCION" "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --quiet
echo "[start_stop_vm] Hecho."
