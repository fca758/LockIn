#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: cerrar_puerto.sh <nombre_regla>
Borra una regla de firewall (pide confirmación). Usa -y para omitir confirmación.
EOF
}
YES=0; ARGS=()
for a in "$@"; do case "$a" in -y|--yes) YES=1 ;; -h|--help) usage; exit 0 ;; *) ARGS+=("$a") ;; esac; done
[[ ${#ARGS[@]} -lt 1 ]] && { usage; exit 1; }
REGLA="${ARGS[0]}"; PROJECT="${PROJECT:-fca758}"
if ! gcloud compute firewall-rules describe "$REGLA" --project="$PROJECT" >/dev/null 2>&1; then
  echo "[cerrar_puerto] La regla $REGLA no existe."; exit 0
fi
if [[ $YES -eq 0 ]]; then
  read -rp "¿Borrar la regla $REGLA? [s/N] " r; [[ "$r" =~ ^[sSyY]$ ]] || { echo "[cerrar_puerto] Cancelado."; exit 1; }
fi
gcloud compute firewall-rules delete "$REGLA" --project="$PROJECT" --quiet
echo "[cerrar_puerto] Regla $REGLA borrada."
