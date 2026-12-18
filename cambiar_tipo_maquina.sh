#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: cambiar_tipo_maquina.sh <nombre_maquina> <tipo_maquina> [zona]
Apaga una VM, cambia su tipo de máquina y la vuelve a encender.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
NOMBRE="$1"; TIPO="$2"; ZONA="${3:-}";
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[cambiar_tipo_maquina] VM '$NOMBRE' no encontrada." >&2; exit 2; }
echo "[cambiar_tipo_maquina] Apagando $NOMBRE (zona $ZONA)..."
gcloud compute instances stop "$NOMBRE" --zone="$ZONA" --quiet
echo "[cambiar_tipo_maquina] Cambiando tipo a $TIPO..."
gcloud compute instances set-machine-type "$NOMBRE" --zone="$ZONA" --machine-type="$TIPO" --quiet
echo "[cambiar_tipo_maquina] Encendiendo $NOMBRE..."
gcloud compute instances start "$NOMBRE" --zone="$ZONA" --quiet
echo "[cambiar_tipo_maquina] Hecho. $NOMBRE ahora es $TIPO."
