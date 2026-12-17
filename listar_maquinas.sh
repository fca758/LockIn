#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: listar_maquinas.sh [filtro_nombre]
Lista VMs del proyecto (nombre, zona, estado, IP interna, IP externa).
  filtro_nombre  (opcional) filtra por nombre (substring).
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { usage; exit 0; }
FILTRO="${1:-}";
echo "[listar_maquinas] VMs en${FILTRO:+ (filtro: $FILTRO)}"
ARGS=(gcloud compute instances list --format="table(name,zone.basename(),status,networkInterfaces[0].networkIP:label=INTERNA,networkInterfaces[0].accessConfigs[0].natIP:label=EXTERNA)")
[[ -n "$FILTRO" ]] && ARGS+=(--filter="name~$FILTRO")
"${ARGS[@]}"
