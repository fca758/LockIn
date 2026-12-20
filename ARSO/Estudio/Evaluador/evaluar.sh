#!/usr/bin/env bash
# evaluar.sh — "script del profesor" simulado (SOLO LECTURA)
#
# Uso:
#   set -a; source perfil.env; set +a
#   ./evaluar.sh proyecto|compute|storage|red|servicios|k8s|todo
#   ./evaluar.sh B01..B12
#   ./evaluar.sh --list
#
# No crea, modifica ni borra recursos. Solo consulta gcloud, kubectl, curl y SSH.

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$HERE/perfil.env" ]]; then
  # shellcheck disable=SC1091
  set -a; source "$HERE/perfil.env"; set +a
fi

: "${LOGIN:=ga110}"
: "${PROJECT:=$(gcloud config get-value project 2>/dev/null)}"
: "${REGION:=us-central1}"
: "${ZONE:=us-central1-a}"
: "${PROFESOR_EMAIL:=}"
: "${PROFESOR_ROLE:=roles/owner}"
: "${REQUIRED_APIS:=}"
: "${BILLING_ACCOUNT:=}"
: "${SSH_KEY:=$HOME/.ssh/${LOGIN}-ssh-key}"
: "${SSH_USER:=ubuntu}"
: "${VM:=servidor-$LOGIN}"
: "${MOUNT_PATH:=/mnt/disks/mnt_dir}"
: "${HTTP_URL:=}"
: "${HTTPS_URL:=}"
: "${LB_IP:=}"
: "${TEST_FROM:=}"
: "${TEST_TO:=}"
: "${TEST_PORT:=}"

OK=0; FAIL=0; WARN=0; SKIP=0
ok()   { printf '  \033[32mPASS\033[0m  %s\n' "$*"; OK=$((OK+1)); }
fail() { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; FAIL=$((FAIL+1)); }
warn() { printf '  \033[33mWARN\033[0m  %s\n' "$*"; WARN=$((WARN+1)); }
skip() { printf '  \033[90mSKIP\033[0m  %s\n' "$*"; SKIP=$((SKIP+1)); }
hdr()  { printf '\n\033[1m== %s ==\033[0m\n' "$*"; }

gc() { gcloud --project="$PROJECT" --quiet "$@" 2>/dev/null; }

vm_ip() {
  local name="$1" zone="$2" ip
  ip=$(gc compute instances describe "$name" --zone="$zone" \
    --format="value(networkInterfaces[0].accessConfigs[0].natIP)")
  [[ -z "$ip" ]] && ip=$(gc compute instances describe "$name" --zone="$zone" \
    --format="value(networkInterfaces[0].networkIP)")
  printf '%s' "$ip"
}

remote() {
  local ip="$1"; shift
  timeout 15 ssh -i "$SSH_KEY" -o BatchMode=yes -o IdentitiesOnly=yes \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=8 "$SSH_USER@$ip" "$@" 2>/dev/null
}

http_code() {
  local url="$1"
  curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "$url" 2>/dev/null || echo "000"
}

# ---------------------------------------------------------------- checks

check_proyecto() {
  hdr "Proyecto, facturación e IAM"
  if [[ -z "$PROJECT" || "$PROJECT" == "(unset)" ]]; then
    fail "sin proyecto (gcloud config set project)"; return
  fi
  local state
  state=$(gc projects describe "$PROJECT" --format="value(lifecycleState)")
  [[ "$state" == "ACTIVE" ]] && ok "proyecto ACTIVE ($PROJECT)" || fail "proyecto no activo: ${state:-desconocido}"

  local billing
  billing=$(gc billing projects describe "$PROJECT" --format="value(billingEnabled)")
  [[ "$billing" == "True" ]] && ok "facturación enlazada" || fail "facturación NO enlazada"

  if [[ -n "$PROFESOR_EMAIL" ]]; then
    local role
    role=$(gc projects get-iam-policy "$PROJECT" \
      --flatten="bindings[].members" \
      --filter="bindings.members:$PROFESOR_EMAIL" \
      --format="value(bindings.role)")
    [[ "$role" == *"$PROFESOR_ROLE"* ]] && ok "profesor con $PROFESOR_ROLE ($PROFESOR_EMAIL)" \
      || fail "profesor sin $PROFESOR_ROLE (roles: ${role:-ninguno})"
  else
    skip "PROFESOR_EMAIL vacío"
  fi

  if [[ -n "$REQUIRED_APIS" ]]; then
    local enabled need
    enabled=$(gc services list --enabled --format="value(config.name)" | tr '\n' ' ')
    IFS=',' read -r -a need_list <<< "$REQUIRED_APIS"
    for need in "${need_list[@]}"; do
      [[ "$enabled" == *"$need"* ]] && ok "API $need" || fail "API $need no habilitada"
    done
  else
    skip "REQUIRED_APIS vacío (APIs se habilitan por bloque)"
  fi

  if [[ -n "$BILLING_ACCOUNT" ]]; then
    local b
    b=$(gcloud billing budgets list --billing-account="$BILLING_ACCOUNT" --format="value(displayName)" 2>/dev/null)
    [[ -n "$b" ]] && ok "presupuesto: $(echo "$b" | tr '\n' ' ')" || warn "sin presupuesto visible en $BILLING_ACCOUNT"
  else
    skip "BILLING_ACCOUNT vacío (no se comprueba presupuesto)"
  fi

  local sshrange
  sshrange=$(gc compute firewall-rules describe default-allow-ssh --format="value(sourceRanges.list())")
  if [[ "$sshrange" == "0.0.0.0/0" ]]; then
    warn "default-allow-ssh abierta a 0.0.0.0/0 (endurecer)"
  elif [[ -n "$sshrange" ]]; then
    ok "SSH restringido ($sshrange)"
  else
    skip "no existe default-allow-ssh"
  fi

  local keys
  keys=$(gc compute project-info describe --flatten="commonInstanceMetadata.items[]" \
    --filter="key=ssh-keys" --format="value(value)")
  [[ -n "$keys" ]] && ok "metadatos ssh-keys presentes" || warn "sin ssh-keys en metadatos del proyecto"
}

check_compute() {
  hdr "Cómputo y acceso"
  local total
  total=$(gc compute instances list --format="value(name)" | wc -l)
  [[ "$total" -gt 0 ]] && ok "$total instancia(s)" || { fail "no hay instancias"; return; }

  local status
  status=$(gc compute instances describe "$VM" --zone="$ZONE" --format="value(status)")
  if [[ "$status" == "RUNNING" ]]; then
    ok "$VM RUNNING en $ZONE"
  else
    fail "$VM en estado ${status:-no encontrada} (zona $ZONE)"
  fi

  local ip
  ip=$(vm_ip "$VM" "$ZONE")
  if [[ -z "$ip" ]]; then
    fail "$VM sin IP"
    return
  fi
  ok "$VM IP: $ip"

  if [[ -f "$SSH_KEY" ]]; then
    local out
    out=$(remote "$ip" "hostname; whoami")
    if [[ -n "$out" ]]; then
      ok "SSH por clave funciona ($(echo "$out" | tr '\n' ' '))"
    else
      fail "SSH por clave falla (revisa usuario $SSH_USER, clave y firewall)"
    fi
  else
    skip "no existe la clave $SSH_KEY"
  fi

  local nips
  nips=$(gc compute addresses list --format="value(name)" | wc -l)
  if [[ "$nips" -gt 0 ]]; then
    ok "$nips IP(s) estática(s) reservada(s)"
  else
    warn "sin IPs estáticas (si el enunciado las pide, faltan)"
  fi

  if [[ -n "$HTTP_URL" ]]; then
    local code
    code=$(http_code "$HTTP_URL")
    [[ "$code" == "200" ]] && ok "HTTP 200 en $HTTP_URL" || fail "HTTP $code en $HTTP_URL"
  else
    skip "HTTP_URL vacío"
  fi
}

check_storage() {
  hdr "Discos, RAID y backups"
  local disks
  disks=$(gc compute disks list --format="value(name)" | wc -l)
  [[ "$disks" -gt 0 ]] && ok "$disks disco(s)" || fail "no hay discos"

  local snaps imgs
  snaps=$(gc compute snapshots list --format="value(name)" | wc -l)
  imgs=$(gc compute images list --no-standard-images --format="value(name)" | wc -l)
  ok "$snaps snapshot(s), $imgs imagen(es) privada(s)"

  local ip
  ip=$(vm_ip "$VM" "$ZONE")
  if [[ -z "$ip" || ! -f "$SSH_KEY" ]]; then
    skip "sin SSH a $VM (no se puede comprobar dentro)"
    return
  fi

  local host
  host=$(remote "$ip" "hostname")
  if [[ -z "$host" ]]; then
    skip "SSH no disponible; no se comprueba el interior"
    return
  fi

  local mnt
  mnt=$(remote "$ip" "findmnt -n '$MOUNT_PATH' 2>/dev/null | head -1")
  [[ -n "$mnt" ]] && ok "montaje activo en $MOUNT_PATH" || fail "nada montado en $MOUNT_PATH"

  local fstab
  fstab=$(remote "$ip" "grep -c '$MOUNT_PATH' /etc/fstab 2>/dev/null")
  [[ "${fstab:-0}" -gt 0 ]] && ok "entrada en /etc/fstab" || fail "sin entrada en /etc/fstab (no persiste)"

  local md
  md=$(remote "$ip" "cat /proc/mdstat 2>/dev/null | grep -E '^md' | tr '\n' ' '")
  if [[ -n "$md" ]]; then
    ok "RAID detectado: $md"
    local detail
    detail=$(remote "$ip" "sudo -n mdadm --detail /dev/md0 2>/dev/null | grep -E 'State|Failed|Active Devices' | tr '\n' ' '")
    [[ -n "$detail" ]] && ok "mdadm: $detail" || warn "no se pudo leer mdadm --detail (¿sudo sin password?)"
  else
    skip "sin RAID visible"
  fi

  local backup
  backup=$(remote "$ip" "ls -1t '$MOUNT_PATH'/copia-*.tar.gz 2>/dev/null | head -1")
  [[ -n "$backup" ]] && ok "backup reciente: $(basename "$backup")" || warn "sin copias copia-*.tar.gz"

  local proc
  proc=$(remote "$ip" "cat /proc/mdstat 2>/dev/null | grep -cE '^md'")
  [[ "${proc:-0}" -gt 0 ]] && remote "$ip" "test -f /etc/mdadm/mdadm.conf" && ok "mdadm.conf presente" || true
}

check_red() {
  hdr "Redes, rutas y firewall"
  local nets
  nets=$(gc compute networks list --format="value(name)" | tr '\n' ' ')
  [[ -n "$nets" ]] && ok "redes: $nets" || fail "sin redes"

  local subs
  subs=$(gc compute networks subnets list --format="value(name)" | wc -l)
  [[ "$subs" -gt 0 ]] && ok "$subs subred(es)" || warn "sin subredes"

  local routes
  routes=$(gc compute routes list --format="value(name)" | wc -l)
  ok "$routes ruta(s)"

  local fw
  fw=$(gc compute firewall-rules list --format="value(name)" | wc -l)
  [[ "$fw" -gt 0 ]] && ok "$fw regla(s) de firewall" || fail "sin reglas de firewall"

  if [[ -n "$TEST_FROM" && -n "$TEST_TO" ]]; then
    local out
    if [[ "$TEST_PORT" != "" ]]; then
      out=$(gcloud --project="$PROJECT" --quiet compute ssh "$TEST_FROM" --zone="$ZONE" \
        --command="timeout 5 bash -c '</dev/tcp/$TEST_TO/$TEST_PORT' && echo OPEN || echo CLOSED" 2>/dev/null | tail -1)
      if [[ "$out" == "OPEN" ]]; then ok "TCP $TEST_TO:$TEST_PORT abierto desde $TEST_FROM"
      else fail "TCP $TEST_TO:$TEST_PORT cerrado desde $TEST_FROM"; fi
    else
      out=$(gcloud --project="$PROJECT" --quiet compute ssh "$TEST_FROM" --zone="$ZONE" \
        --command="ping -c 2 -W 2 $TEST_TO >/dev/null 2>&1 && echo OK || echo FAIL" 2>/dev/null | tail -1)
      [[ "$out" == "OK" ]] && ok "ping $TEST_FROM -> $TEST_TO" || fail "ping $TEST_FROM -> $TEST_TO falla"
    fi
  else
    skip "TEST_FROM/TEST_TO vacíos (no se prueba conectividad)"
  fi
}

check_servicios() {
  hdr "Servicios web y contenedores"
  local any=0

  if [[ -n "$HTTP_URL" ]]; then
    any=1
    local code; code=$(http_code "$HTTP_URL")
    [[ "$code" == "200" ]] && ok "HTTP 200 $HTTP_URL" || fail "HTTP $code $HTTP_URL"
  fi
  if [[ -n "$HTTPS_URL" ]]; then
    any=1
    local code; code=$(http_code "$HTTPS_URL")
    [[ "$code" == "200" ]] && ok "HTTPS 200 $HTTPS_URL" || fail "HTTPS $code $HTTPS_URL"
  fi
  if [[ -n "$LB_IP" ]]; then
    any=1
    local code; code=$(http_code "http://$LB_IP")
    [[ "$code" == "200" ]] && ok "LB 200 http://$LB_IP" || fail "LB HTTP $code"
  fi
  [[ "$any" == "0" ]] && skip "sin URLs configuradas"

  local ip; ip=$(vm_ip "$VM" "$ZONE")
  if [[ -n "$ip" && -f "$SSH_KEY" ]]; then
    local dock
    dock=$(remote "$ip" "docker ps --format '{{.Names}}' 2>/dev/null | tr '\n' ' '")
    if [[ -n "$dock" ]]; then
      ok "contenedores: $dock"
      local svc
      svc=$(remote "$ip" "docker service ls --format '{{.Name}} {{.Replicas}}' 2>/dev/null | tr '\n' ' '")
      [[ -n "$svc" ]] && ok "servicios Swarm: $svc"
      local nodes
      nodes=$(remote "$ip" "docker node ls --format '{{.Hostname}} {{.Status}}' 2>/dev/null | wc -l")
      [[ "${nodes:-0}" -gt 0 ]] && ok "$nodes nodo(s) Swarm"
    else
      skip "sin contenedores en $VM"
    fi
  else
    skip "sin SSH para comprobar Docker"
  fi
}

check_k8s() {
  hdr "Kubernetes"
  if ! command -v kubectl >/dev/null 2>&1; then
    fail "kubectl no instalado"; return
  fi
  if ! kubectl version --client >/dev/null 2>&1; then
    fail "kubectl no funciona"; return
  fi
  local ctx
  ctx=$(kubectl config current-context 2>/dev/null)
  [[ -n "$ctx" ]] && ok "contexto: $ctx" || { fail "sin contexto (get-credentials)"; return; }

  local nodes ready
  nodes=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
  ready=$(kubectl get nodes --no-headers 2>/dev/null | grep -c ' Ready')
  [[ "$nodes" -gt 0 ]] && ok "$ready/$nodes nodos Ready" || fail "sin nodos"

  local dep
  dep=$(kubectl get deployments --no-headers 2>/dev/null | wc -l)
  [[ "$dep" -gt 0 ]] && ok "$dep deployment(s)" || fail "sin deployments"

  local svc ext
  svc=$(kubectl get svc --no-headers 2>/dev/null | wc -l)
  ext=$(kubectl get svc --no-headers 2>/dev/null | awk '$4 ~ /^[0-9]+\./ {c++} END{print c+0}')
  [[ "$svc" -gt 0 ]] && ok "$svc service(s), $ext con IP externa" || warn "sin services"

  local pvc bound
  pvc=$(kubectl get pvc --no-headers 2>/dev/null | wc -l)
  bound=$(kubectl get pvc --no-headers 2>/dev/null | grep -c Bound)
  [[ "$pvc" -gt 0 ]] && ok "$bound/$pvc PVC Bound" || skip "sin PVC"
}

# ---------------------------------------------------------------- main

usage() {
  cat <<'EOF'
Uso: ./evaluar.sh <objetivo>

Objetivos:
  proyecto    facturación, IAM, APIs, firewall, metadatos
  compute     instancias, estado, IP, SSH, HTTP
  storage     discos, fstab, RAID, backups, snapshots
  red         redes, subredes, rutas, firewall, conectividad
  servicios   HTTP/HTTPS, contenedores, Swarm
  k8s         nodos, deployments, services, PVC
  todo        todos los anteriores

  B01..B12    atajo al objetivo del bloque

Configuración: copia perfil.env.example a perfil.env y rellénalo.
EOF
}

list_checks() {
  usage
  cat <<'EOF'

Atajos:
  B01 -> proyecto     B02 -> compute      B03 -> storage
  B04 -> storage      B05 -> storage      B06 -> red
  B07 -> red          B08 -> servicios    B09 -> servicios
  B10 -> k8s          B11 -> servicios    B12 -> todo
EOF
}

target="${1:-todo}"
case "$target" in
  -h|--help) usage; exit 0 ;;
  --list) list_checks; exit 0 ;;
  proyecto) check_proyecto ;;
  compute) check_compute ;;
  storage) check_storage ;;
  red) check_red ;;
  servicios) check_servicios ;;
  k8s) check_k8s ;;
  todo|all)
    check_proyecto; check_compute; check_storage; check_red; check_servicios; check_k8s ;;
  B01) check_proyecto ;;
  B02) check_compute ;;
  B03|B04|B05) check_storage ;;
  B06|B07) check_red ;;
  B08|B09|B11) check_servicios ;;
  B10) check_k8s ;;
  B12) check_proyecto; check_compute; check_storage; check_red; check_servicios; check_k8s ;;
  *) echo "Objetivo desconocido: $target" >&2; usage; exit 2 ;;
esac

echo
echo "============================================================"
printf ' Resultado: \033[32m%d PASS\033[0m · \033[33m%d WARN\033[0m · \033[31m%d FAIL\033[0m · %d SKIP\n' \
  "$OK" "$WARN" "$FAIL" "$SKIP"
echo "============================================================"
[[ "$FAIL" -eq 0 ]]
