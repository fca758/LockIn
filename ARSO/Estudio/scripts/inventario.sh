#!/usr/bin/env bash
# inventario.sh — inventario de recursos y avisos de coste (SOLO LECTURA)
#
# Uso:
#   ./inventario.sh                     # proyecto activo de gcloud
#   ./inventario.sh --project ID
#
# No crea, modifica ni borra nada.

set -uo pipefail

PROJECT="${PROJECT:-$(gcloud config get-value project 2>/dev/null)}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; exit 2 ;;
  esac
done

[[ -n "$PROJECT" ]] || { echo "No hay proyecto activo. Usa --project ID" >&2; exit 2; }

gc() { gcloud --project="$PROJECT" --quiet "$@"; }

ACCOUNT="$(gcloud config get-value account 2>/dev/null)"
[[ -n "$ACCOUNT" && "$ACCOUNT" != "(unset)" ]] || ACCOUNT="(sin cuenta activa)"

echo "============================================================"
echo " Inventario — proyecto: $PROJECT"
echo " Cuenta: $ACCOUNT"
echo "============================================================"

echo
echo "## Facturación"
gc billing projects describe "$PROJECT" --format="table(billingAccountName,billingEnabled)" 2>/dev/null \
  || echo "  (sin acceso a facturación)"

echo
echo "## Cómputo"
gc compute instances list \
  --format="table(name,zone.basename(),status,machineType.basename(),networkInterfaces[0].accessConfigs[0].natIP)" 2>/dev/null

echo
echo "## Discos"
gc compute disks list --format="table(name,zone.basename(),sizeGb,type.basename(),users.basename())" 2>/dev/null

echo
echo "## IPs estáticas (facturan si no están en uso)"
gc compute addresses list --format="table(name,address,region.basename(),status,addressType)" 2>/dev/null

echo
echo "## Snapshots e imágenes"
gc compute snapshots list --format="table(name,diskSizeGb,status)" 2>/dev/null
gc compute images list --no-standard-images --format="table(name,status,diskSizeGb)" 2>/dev/null

echo
echo "## Redes y firewall"
gc compute networks list --format="table(name,subnetMode)" 2>/dev/null
gc compute firewall-rules list \
  --format="table(name,network.basename(),direction,sourceRanges.list(),allowed[].map().firewall_rule().list())" 2>/dev/null

echo
echo "## Clústeres GKE"
gc container clusters list --format="table(name,zone,status,currentNodeCount)" 2>/dev/null

echo
echo "## Cloud Run"
gc run services list --format="table(metadata.name,status.url,status.conditions[0].status)" 2>/dev/null

echo
echo "## Artifact Registry"
gc artifacts repositories list --format="table(name,format,location)" 2>/dev/null

echo
echo "## Avisos"
WARN=0
UNUSED_IPS=$(gc compute addresses list --filter="status=RESERVED" --format="value(name)" 2>/dev/null)
if [[ -n "$UNUSED_IPS" ]]; then
  echo "  - IPs reservadas sin usar (facturan): $UNUSED_IPS"
  WARN=1
fi
ORPHAN_DISKS=$(gc compute disks list --filter="-users:*" --format="value(name)" 2>/dev/null)
if [[ -n "$ORPHAN_DISKS" ]]; then
  echo "  - Discos sin VM adjunta (facturan): $ORPHAN_DISKS"
  WARN=1
fi
[[ "$WARN" == "0" ]] && echo "  - Sin avisos evidentes"
echo
