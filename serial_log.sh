#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: serial_log.sh <nombre_maquina> [zona] [lineas]
Muestra el log de puerto serie (útil para ver el startup-script). Por defecto 80 líneas.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-}"; LINEAS="${3:-80}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[serial_log] VM '$NOMBRE' no encontrada." >&2; exit 2; }
echo "[serial_log] Últimas $LINEAS líneas de $NOMBRE ($ZONA):"
gcloud compute instances get-serial-port-output "$NOMBRE" --project="$PROJECT" --zone="$ZONA" | tail -n "$LINEAS"
