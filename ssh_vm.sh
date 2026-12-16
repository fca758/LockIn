#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: ssh_vm.sh <nombre_maquina> [zona] [usuario]
Abre SSH por gcloud con zona autodetectada. Usuario por defecto: el de gcloud.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-}"; USUARIO="${3:-}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[ssh_vm] VM '$NOMBRE' no encontrada." >&2; exit 2; }
TARGET="$NOMBRE"; [[ -n "$USUARIO" ]] && TARGET="$USUARIO@$NOMBRE"
echo "[ssh_vm] Conectando a $TARGET (zona $ZONA, proyecto $PROJECT)..."
exec gcloud compute ssh "$TARGET" --project="$PROJECT" --zone="$ZONA"
