#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: anadir_propietario_proyecto.sh <email>

Añade un correo (usuario Google) como propietario (roles/owner) del proyecto activo.

Ejemplo:
  anadir_propietario_proyecto.sh alguien@example.com
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]]; then
  usage
  exit $(( $# < 1 ? 1 : 0 ))
fi

EMAIL="$1"

if [[ ! "$EMAIL" =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]]; then
  echo "[anadir_propietario_proyecto] Email no válido: $EMAIL" >&2
  exit 1
fi

PROYECTO_ACTIVO="$(gcloud config get-value project 2>/dev/null)"
echo "[anadir_propietario_proyecto] Añadiendo $EMAIL como propietario (roles/owner) en $PROYECTO_ACTIVO..."
gcloud projects add-iam-policy-binding "$PROYECTO_ACTIVO" \
  --member="user:$EMAIL" \
  --role="roles/owner" \
  --quiet

echo "[anadir_propietario_proyecto] Hecho. $EMAIL es propietario de $PROYECTO_ACTIVO."
