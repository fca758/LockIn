#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: borrar_maquina.sh <nombre_maquina> [zona] [-y]
Borra una VM (pide confirmación). No borra discos extra automáticamente salvo los de arranque según política por defecto.
EOF
}
YES=0; ARGS=()
for a in "$@"; do case "$a" in -y|--yes) YES=1 ;; -h|--help) usage; exit 0 ;; *) ARGS+=("$a") ;; esac; done
[[ ${#ARGS[@]} -lt 1 ]] && { usage; exit 1; }
NOMBRE="${ARGS[0]}"; ZONA="${ARGS[1]:-}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[borrar_maquina] VM '$NOMBRE' no encontrada." >&2; exit 2; }
if [[ $YES -eq 0 ]]; then
  read -rp "¿Borrar la VM $NOMBRE (zona $ZONA)? [s/N] " r; [[ "$r" =~ ^[sSyY]$ ]] || { echo "[borrar_maquina] Cancelado."; exit 1; }
fi
gcloud compute instances delete "$NOMBRE" --project="$PROJECT" --zone="$ZONA" --quiet
echo "[borrar_maquina] VM $NOMBRE borrada."
