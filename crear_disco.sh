#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: crear_disco.sh <nombre_disco> <tamano_gb> [zona]
Crea un disco persistente (pd-standard). Zona por defecto: us-east1-b.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 2 ]] && { usage; exit $(( $#<2?1:0 )); }
DISCO="$1"; TAM="$2"; ZONA="${3:-us-east1-b}"; PROJECT="${PROJECT:-fca758}"
echo "[crear_disco] Creando disco $DISCO (${TAM}GB) en $ZONA ($PROJECT)..."
gcloud compute disks create "$DISCO" --project="$PROJECT" --zone="$ZONA" --size="${TAM}GB" --type=pd-standard --quiet
echo "[crear_disco] Disco $DISCO creado."
