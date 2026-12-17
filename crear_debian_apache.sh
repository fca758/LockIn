#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: crear_debian_apache.sh <nombre_maquina> [zona]

Crea una VM Debian 12 con Apache instalado y en marcha.
- Zona por defecto: europe-southwest1-b
- Tag de red: http-server (y se crea/asegura la regla allow-http tcp:80)

Variable opcional:
  MACHINE_TYPE  Tipo de máquina (por defecto: e2-micro)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]]; then
  usage
  exit $(( $# < 1 ? 1 : 0 ))
fi

NOMBRE="$1"
ZONA="${2:-europe-southwest1-b}"
MACHINE_TYPE="${MACHINE_TYPE:-e2-micro}"

STARTUP='#!/bin/bash
set -euxo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y apache2
systemctl enable --now apache2
echo "<h1>'"$NOMBRE"'</h1><p>Apache listo.</p>" > /var/www/html/index.html
'

echo "[crear_debian_apache] Creando VM $NOMBRE (Debian 12 + Apache) en $ZONA..."
gcloud compute instances create "$NOMBRE" \
  --zone="$ZONA" \
  --machine-type="$MACHINE_TYPE" \
  --image-family=debian-12 --image-project=debian-cloud \
  --boot-disk-size=10GB --boot-disk-type=pd-standard \
  --tags=http-server \
  --metadata=startup-script="$STARTUP" \
  --quiet

if ! gcloud compute firewall-rules describe allow-http >/dev/null 2>&1; then
  echo "[crear_debian_apache] Creando regla de firewall allow-http (tcp:80, tag http-server)..."
  gcloud compute firewall-rules create allow-http \
    --network=default --direction=INGRESS --action=ALLOW \
    --rules=tcp:80 --source-ranges=0.0.0.0/0 --target-tags=http-server --quiet
else
  echo "[crear_debian_apache] Regla allow-http ya existe."
fi

IP="$(gcloud compute instances describe "$NOMBRE" --zone="$ZONA" --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"
echo "[crear_debian_apache] Lista. IP externa: ${IP:-<sin IP externa>}"
echo "[crear_debian_apache] Prueba en unos minutos: http://${IP:-<IP>}/ (Apache se instala en el primer arranque)."
