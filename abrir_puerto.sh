#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: abrir_puerto.sh <nombre_regla> <tcp:PUERTO|udp:PUERTO> [tag_destino] [rango_origen]
Crea una regla de firewall de entrada si no existe.
  tag_destino  (opcional) limita a VMs con esa etiqueta; si se omite, aplica a todas.
  rango_origen (por defecto 0.0.0.0/0)
Ej: abrir_puerto.sh allow-http tcp:80 http-server
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
REGLA="$1"; PUERTO="$2"; TAG="${3:-}"; RANGO="${4:-0.0.0.0/0}"; PROJECT="${PROJECT:-fca758}"; NETWORK="${NETWORK:-default}"
if gcloud compute firewall-rules describe "$REGLA" --project="$PROJECT" >/dev/null 2>&1; then
  echo "[abrir_puerto] La regla $REGLA ya existe."; exit 0
fi
echo "[abrir_puerto] Creando regla $REGLA ($PUERTO, origen $RANGO)..."
CMD=(gcloud compute firewall-rules create "$REGLA" --project="$PROJECT" --network="$NETWORK" --direction=INGRESS --action=ALLOW --rules="$PUERTO" --source-ranges="$RANGO" --quiet)
[[ -n "$TAG" ]] && CMD+=(--target-tags="$TAG")
"${CMD[@]}"
echo "[abrir_puerto] Regla $REGLA creada."
