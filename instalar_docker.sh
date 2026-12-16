#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: instalar_docker.sh <nombre_maquina> [zona] [usuario=ubuntu]
Instala Docker y docker-compose en una VM Ubuntu/Debian existente (vía gcloud ssh).
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]] && { usage; exit $(( $#<1?1:0 )); }
NOMBRE="$1"; ZONA="${2:-}"; USUARIO="${3:-ubuntu}"; PROJECT="${PROJECT:-fca758}"
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[instalar_docker] VM '$NOMBRE' no encontrada." >&2; exit 2; }
echo "[instalar_docker] Instalando Docker en $NOMBRE ($ZONA, $USUARIO)..."
gcloud compute ssh "$USUARIO@$NOMBRE" --zone="$ZONA" --project="$PROJECT" --command '
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update
sudo apt-get install -y docker.io docker-compose curl ca-certificates
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER" || true
docker --version
docker-compose --version || true
echo "[remote] Docker instalado. Cierra sesión y vuelve a entrar para usar docker sin sudo."
'
echo "[instalar_docker] Hecho."
