#!/usr/bin/env bash
# verificar-entorno.sh — comprueba el equipo local (SOLO LECTURA)
#
# Uso:
#   ./verificar-entorno.sh
#   ./verificar-entorno.sh --login ga110
#
# No instala, no configura y no modifica nada.

set -uo pipefail

LOGIN="${LOGIN:-ga110}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --login) LOGIN="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; exit 2 ;;
  esac
done

OK=0; FAIL=0; WARN=0
ok()   { echo "  ✅ $*"; OK=$((OK+1)); }
fail() { echo "  ❌ $*"; FAIL=$((FAIL+1)); }
warn() { echo "  ⚠️  $*"; WARN=$((WARN+1)); }

echo "============================================================"
echo " Verificación del entorno local (solo lectura)"
echo " Fecha: $(date '+%Y-%m-%d %H:%M')"
echo "============================================================"

echo
echo "## Sistema"
echo "  OS: $(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME")"
echo "  Kernel: $(uname -r)"
echo "  Disco libre en \$HOME: $(df -h "$HOME" | awk 'NR==2{print $4}')"
echo "  Memoria: $(free -h | awk '/^Mem:/{print $2}')"

echo
echo "## Herramientas"
for t in gcloud docker kubectl jq curl ssh ssh-keygen mdadm; do
  if command -v "$t" >/dev/null 2>&1; then
    case "$t" in
      gcloud) v=$(gcloud --version 2>/dev/null | head -1) ;;
      docker) v=$(docker --version 2>/dev/null) ;;
      kubectl) v=$(kubectl version --client 2>/dev/null | head -1) ;;
      ssh|ssh-keygen) v=$(ssh -V 2>&1 | head -1) ;;
      *) v=$($t --version 2>&1 | head -1) ;;
    esac
    ok "$t — $v"
  else
    warn "$t no está instalado (puede no ser necesario)"
  fi
done
for t in terraform helm shellcheck nc dig; do
  command -v "$t" >/dev/null 2>&1 && ok "$t disponible" || warn "$t no instalado (opcional)"
done

echo
echo "## gcloud: autenticación"
if ! command -v gcloud >/dev/null 2>&1; then
  fail "sin gcloud: no se puede continuar con GCP"
else
  ACCOUNT=$(gcloud config get-value account 2>/dev/null)
  PROJECT=$(gcloud config get-value project 2>/dev/null)
  REGION=$(gcloud config get-value compute/region 2>/dev/null)
  ZONE=$(gcloud config get-value compute/zone 2>/dev/null)
  [[ -n "$ACCOUNT" && "$ACCOUNT" != "(unset)" ]] && ok "cuenta activa: $ACCOUNT" || fail "sin cuenta activa (gcloud auth login)"
  [[ -n "$PROJECT" && "$PROJECT" != "(unset)" ]] && ok "proyecto activo: $PROJECT" || fail "sin proyecto activo (gcloud config set project)"
  echo "  región/zona: ${REGION:-(unset)} / ${ZONE:-(unset)}"

  echo
  echo "## gcloud: configuraciones"
  if gcloud config configurations list >/dev/null 2>&1; then
    gcloud config configurations list --format="table(name,is_active,account,project)" 2>/dev/null | sed 's/^/  /'
    if gcloud config configurations describe lab >/dev/null 2>&1; then
      ok "existe el perfil 'lab'"
    else
      warn "no existe el perfil 'lab' (crear antes de practicar)"
    fi
    if gcloud config configurations describe ual >/dev/null 2>&1; then
      ok "existe el perfil 'ual'"
    else
      warn "no existe el perfil 'ual' (crear antes del examen)"
    fi
  fi

  echo
  echo "## Seguridad de contexto"
  if [[ "$ACCOUNT" == *"inlumine.ual.es"* ]]; then
    warn "cuenta INSTITUCIONAL activa ($ACCOUNT)"
    echo "     Si vas a practicar, activa el perfil personal: gcloud config configurations activate lab"
    echo "     En el examen, esta es la cuenta correcta."
  elif [[ -n "$ACCOUNT" ]]; then
    ok "cuenta personal activa ($ACCOUNT) — modo laboratorio"
  fi
fi

echo
echo "## Claves SSH"
KEY="$HOME/.ssh/${LOGIN}-ssh-key"
if [[ -f "$KEY" ]]; then
  ok "clave privada: $KEY"
  PERMS=$(stat -c '%a' "$KEY" 2>/dev/null)
  [[ "$PERMS" == "600" ]] && ok "permisos 600 correctos" || warn "permisos $PERMS (deberían ser 600: chmod 600 $KEY)"
  [[ -f "$KEY.pub" ]] && ok "clave pública: $KEY.pub" || warn "falta $KEY.pub"
  ssh-keygen -y -f "$KEY" >/dev/null 2>&1 && ok "la clave privada es legible" || fail "no se puede leer la clave (¿passphrase?)"
else
  warn "no existe $KEY (se creará en B02)"
fi

echo
echo "## Conectividad"
if curl -fsS --max-time 5 https://ifconfig.me >/dev/null 2>&1; then
  ok "salida a Internet; IP pública: $(curl -fsS --max-time 5 https://ifconfig.me)"
else
  fail "sin salida a Internet"
fi

echo
echo "============================================================"
echo " Resultado: $OK OK · $WARN avisos · $FAIL fallos"
echo "============================================================"
[[ "$FAIL" -eq 0 ]]
