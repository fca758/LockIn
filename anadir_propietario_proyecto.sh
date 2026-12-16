#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: anadir_propietario_proyecto.sh <email> [proyecto]

Añade un correo (usuario Google) como propietario (roles/owner) del proyecto.
  proyecto  (opcional) por defecto: fca758 o $PROJECT

Ejemplo:
  anadir_propietario_proyecto.sh alguien@example.com fca758
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]]; then
  usage
  exit $(( $# < 1 ? 1 : 0 ))
fi

EMAIL="$1"
PROJECT="${2:-${PROJECT:-fca758}}"

if [[ ! "$EMAIL" =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]]; then
  echo "[anadir_propietario_proyecto] Email no válido: $EMAIL" >&2
  exit 1
fi

echo "[anadir_propietario_proyecto] Añadiendo $EMAIL como propietario (roles/owner) en $PROJECT..."
gcloud projects add-iam-policy-binding "$PROJECT" \
  --member="user:$EMAIL" \
  --role="roles/owner" \
  --quiet

echo "[anadir_propietario_proyecto] Hecho. $EMAIL es propietario de $PROJECT."
