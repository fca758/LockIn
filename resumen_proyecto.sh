#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: resumen_proyecto.sh
Vista rápida de recursos en GCP (VMs, discos, IPs, reglas firewall, clusters GKE).
Útil para ver qué queda encendido.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
PROJECT="${PROJECT:-fca758}"
echo "=== [resumen_proyecto] Proyecto: $PROJECT ==="
echo; echo "--- VMs ---"
gcloud compute instances list --project="$PROJECT" --format="table(name,zone.basename(),status,networkInterfaces[0].accessConfigs[0].natIP:label=EXTERNA)" || true
echo; echo "--- Discos ---"
gcloud compute disks list --project="$PROJECT" --format="table(name,zone.basename(),sizeGb,type.basename(),users.basename():label=EN_USO_POR)" || true
echo; echo "--- IPs reservadas ---"
gcloud compute addresses list --project="$PROJECT" --format="table(name,region.basename(),address,status)" || true
echo; echo "--- Reglas firewall (default) ---"
gcloud compute firewall-rules list --project="$PROJECT" --filter="network~default" --format="table(name,allowed,targetTags,sourceRanges)" || true
echo; echo "--- Clusters GKE ---"
gcloud container clusters list --project="$PROJECT" --format="table(name,location,status)" 2>/dev/null || echo "(sin GKE o API no activa)"
