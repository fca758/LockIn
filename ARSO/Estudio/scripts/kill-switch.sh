#!/usr/bin/env bash
# kill-switch.sh — borra/apaga recursos facturables de un proyecto
#
# SEGURO POR DEFECTO: sin --apply solo MUESTRA lo que borraría.
#
# Uso:
#   ./kill-switch.sh                         # dry-run, proyecto activo
#   ./kill-switch.sh --project ID
#   ./kill-switch.sh --project ID --apply    # borra (pide confirmación)
#   ./kill-switch.sh --project ID --apply --delete-project
#
# NO toca la red 'default' ni sus reglas default-* salvo que uses --all.
# Para coste cero de verdad: borra el proyecto completo cuando ya esté corregido.

set -uo pipefail

APPLY=0
DELETE_PROJECT=0
ALL=0
PROJECT="${PROJECT:-$(gcloud config get-value project 2>/dev/null)}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT="${2:-}"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    --delete-project) DELETE_PROJECT=1; shift ;;
    --all) ALL=1; shift ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; exit 2 ;;
  esac
done

[[ -n "$PROJECT" ]] || { echo "No hay proyecto activo. Usa --project ID" >&2; exit 2; }
command -v gcloud >/dev/null || { echo "gcloud no está instalado" >&2; exit 2; }

gc() { gcloud --project="$PROJECT" --quiet "$@"; }
del() {
  printf '  - %s\n' "$*"
  [[ "$APPLY" == "1" ]] && "$@" >/dev/null 2>&1 || true
}
names() { gc "$@" --format="value(name)" 2>/dev/null || true; }

echo "============================================================"
echo " Kill switch — proyecto: $PROJECT"
echo " Modo: $([[ $APPLY == 1 ]] && echo 'BORRAR' || echo 'DRY-RUN')"
echo "============================================================"

if [[ "$APPLY" == "1" ]]; then
  echo
  echo "Vas a borrar recursos de '$PROJECT'."
  read -r -p "Escribe el ID del proyecto para confirmar: " CONFIRM
  [[ "$CONFIRM" == "$PROJECT" ]] || { echo "Cancelado."; exit 1; }
fi

if [[ "$DELETE_PROJECT" == "1" ]]; then
  echo
  echo "== Borrado del proyecto completo =="
  del gcloud projects delete "$PROJECT"
  echo "Hecho. (El proyecto queda ~30 días recuperable.)"
  exit 0
fi

echo
echo "== Balanceadores =="
for n in $(names compute forwarding-rules list); do
  R=$(gc compute forwarding-rules describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  if [[ -n "$R" ]]; then del gcloud compute forwarding-rules delete "$n" --region="$R"
  else del gcloud compute forwarding-rules delete "$n" --global; fi
done
for n in $(names compute target-http-proxies list); do del gcloud compute target-http-proxies delete "$n"; done
for n in $(names compute target-https-proxies list); do del gcloud compute target-https-proxies delete "$n"; done
for n in $(names compute url-maps list); do del gcloud compute url-maps delete "$n"; done
for n in $(names compute backend-services list); do
  REGION=$(gc compute backend-services describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  if [[ -n "$REGION" ]]; then del gcloud compute backend-services delete "$n" --region="$REGION"
  else del gcloud compute backend-services delete "$n" --global; fi
done
for n in $(names compute health-checks list); do del gcloud compute health-checks delete "$n"; done

echo
echo "== MIG y plantillas =="
for n in $(names compute instance-groups managed list); do
  Z=$(gc compute instance-groups managed describe "$n" --format="value(zone.basename())" 2>/dev/null || true)
  R=$(gc compute instance-groups managed describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  if [[ -n "$Z" ]]; then del gcloud compute instance-groups managed delete "$n" --zone="$Z"
  elif [[ -n "$R" ]]; then del gcloud compute instance-groups managed delete "$n" --region="$R"; fi
done
for n in $(names compute instance-templates list); do
  R=$(gc compute instance-templates describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  if [[ -n "$R" ]]; then del gcloud compute instance-templates delete "$n" --region="$R"
  else del gcloud compute instance-templates delete "$n" --global; fi
done

echo
echo "== Instancias =="
for n in $(names compute instances list); do
  Z=$(gc compute instances describe "$n" --format="value(zone.basename())")
  del gcloud compute instances delete "$n" --zone="$Z"
done

echo
echo "== Discos =="
for n in $(names compute disks list); do
  Z=$(gc compute disks describe "$n" --format="value(zone.basename())")
  del gcloud compute disks delete "$n" --zone="$Z"
done

echo
echo "== Snapshots e imágenes =="
for n in $(names compute snapshots list); do del gcloud compute snapshots delete "$n"; done
for n in $(names compute images list --no-standard-images); do del gcloud compute images delete "$n"; done
for n in $(names compute resource-policies list); do
  R=$(gc compute resource-policies describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  [[ -n "$R" ]] && del gcloud compute resource-policies delete "$n" --region="$R"
done

echo
echo "== IPs estáticas =="
for n in $(names compute addresses list); do
  R=$(gc compute addresses describe "$n" --format="value(region.basename())" 2>/dev/null || true)
  if [[ -n "$R" ]]; then del gcloud compute addresses delete "$n" --region="$R"
  else del gcloud compute addresses delete "$n" --global; fi
done

echo
echo "== Cloud Run y Artifact Registry =="
for n in $(names run services list); do
  R=$(gc run services describe "$n" --format="value(metadata.labels.'cloud.googleapis.com/location')" 2>/dev/null || echo "europe-west1")
  del gcloud run services delete "$n" --region="$R"
done
for n in $(names artifacts repositories list); do
  L=$(gc artifacts repositories describe "$n" --format="value(location)" 2>/dev/null || true)
  [[ -n "$L" ]] && del gcloud artifacts repositories delete "$n" --location="$L"
done

echo
echo "== GKE =="
for n in $(names container clusters list); do
  Z=$(gc container clusters describe "$n" --format="value(zone)" 2>/dev/null || true)
  R=$(gc container clusters describe "$n" --format="value(location)" 2>/dev/null || true)
  if [[ -n "$Z" ]]; then del gcloud container clusters delete "$n" --zone="$Z"
  elif [[ -n "$R" ]]; then del gcloud container clusters delete "$n" --region="$R"; fi
done

echo
echo "== Routers/NAT y firewall =="
for n in $(names compute routers list); do
  R=$(gc compute routers describe "$n" --format="value(region.basename())")
  del gcloud compute routers delete "$n" --region="$R"
done
for n in $(names compute firewall-rules list); do
  if [[ "$ALL" != "1" && "$n" == default-* ]]; then
    echo "  ~ se conserva $n (usa --all para borrarla)"
  else
    del gcloud compute firewall-rules delete "$n"
  fi
done

echo
echo "== Redes =="
for n in $(names compute networks list); do
  if [[ "$ALL" != "1" && "$n" == "default" ]]; then
    echo "  ~ se conserva la red default (usa --all para borrarla)"
    continue
  fi
  for s in $(gc compute networks subnets list --filter="network:$n" --format="value(name)" 2>/dev/null || true); do
    R=$(gc compute networks subnets describe "$s" --format="value(region.basename())" 2>/dev/null || true)
    [[ -n "$R" ]] && del gcloud compute networks subnets delete "$s" --region="$R"
  done
  del gcloud compute networks delete "$n"
done

echo
if [[ "$APPLY" == "1" ]]; then
  echo "Terminado. Revisa la facturación (los cargos pueden tardar horas en reflejarse)."
else
  echo "Dry-run terminado. Nada se ha borrado. Repite con --apply."
fi
