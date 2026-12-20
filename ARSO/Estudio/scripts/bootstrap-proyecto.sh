#!/usr/bin/env bash
# bootstrap-proyecto.sh — prepara un proyecto GCP para ARSO
#
# SEGURO POR DEFECTO: sin --apply solo IMPRIME lo que haría (dry-run).
#
# Uso:
#   ./bootstrap-proyecto.sh --project arso-lab-ga110 --billing 0X0X0X-0X0X0X-0X0X0X \
#       --profesor profe.simulado@gmail.com
#   ./bootstrap-proyecto.sh ... --apply
#
# Requiere: gcloud autenticado con una cuenta que pueda crear proyectos y
# enlazar la cuenta de facturación.

set -euo pipefail

APPLY=0
PROJECT=""
BILLING=""
PROFESOR=""
REGION="us-central1"
ZONE="us-central1-a"
LOGIN="${LOGIN:-$(whoami)}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/${LOGIN}-ssh-key}"
WITH_BUDGET=0
BUDGET_AMOUNT="10"
PROFESOR_ROLE="roles/owner"
APIS="compute.googleapis.com,storage.googleapis.com,artifactregistry.googleapis.com,run.googleapis.com,container.googleapis.com,sqladmin.googleapis.com"

uso() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  cat <<'EOF'

Opciones:
  --project ID        ID del proyecto a crear (obligatorio)
  --billing ID        ID de la cuenta de facturación (obligatorio con --apply)
  --profesor EMAIL    Email al que dar roles/owner (obligatorio con --apply)
  --region REGION     Región (defecto: us-central1)
  --zone ZONE         Zona (defecto: us-central1-a)
  --login LOGIN       Identificador personal (defecto: $USER)
  --role ROL          Rol para el profesor (defecto: roles/owner)
  --ssh-key RUTA      Clave pública/privada (defecto: ~/.ssh/$LOGIN-ssh-key)
  --apis LISTA        APIs separadas por comas
  --with-budget       Crea presupuesto (requiere BILLING y gcloud billing budgets)
  --apply             Ejecuta de verdad (sin esto: dry-run)
  -h, --help          Esta ayuda
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT="${2:-}"; shift 2 ;;
    --billing) BILLING="${2:-}"; shift 2 ;;
    --profesor) PROFESOR="${2:-}"; shift 2 ;;
    --region) REGION="${2:-}"; shift 2 ;;
    --zone) ZONE="${2:-}"; shift 2 ;;
    --login) LOGIN="${2:-}"; shift 2 ;;
    --role) PROFESOR_ROLE="${2:-}"; shift 2 ;;
    --ssh-key) SSH_KEY="${2:-}"; shift 2 ;;
    --apis) APIS="${2:-}"; shift 2 ;;
    --with-budget) WITH_BUDGET=1; shift ;;
    --apply) APPLY=1; shift ;;
    -h|--help) uso; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; uso; exit 2 ;;
  esac
done

[[ -n "$PROJECT" ]] || { echo "Falta --project" >&2; exit 2; }
command -v gcloud >/dev/null || { echo "gcloud no está instalado" >&2; exit 2; }

if [[ "$APPLY" == "1" ]]; then
  [[ -n "$BILLING" ]] || { echo "Con --apply necesitas --billing" >&2; exit 2; }
  [[ -n "$PROFESOR" ]] || { echo "Con --apply necesitas --profesor" >&2; exit 2; }
fi

run() {
  printf '  + %s\n' "$*"
  if [[ "$APPLY" == "1" ]]; then
    "$@"
  fi
}

echo "============================================================"
echo " ARSO Lab — bootstrap de proyecto"
echo " Modo: $([[ $APPLY == 1 ]] && echo 'APLICAR (real)' || echo 'DRY-RUN (no cambia nada)')"
echo "============================================================"
echo "Proyecto : $PROJECT"
echo "Facturación: ${BILLING:-<sin especificar>}"
echo "Profesor : ${PROFESOR:-<sin especificar>} (${PROFESOR_ROLE})"
echo "Región/Zona (solo informativo): $REGION / $ZONE"
echo "Login    : $LOGIN"
echo "SSH key  : $SSH_KEY"
echo

if [[ "$APPLY" == "0" ]]; then
  echo "Esto es lo que se ejecutaría:"
  echo
fi

echo "[1/6] Proyecto"
if gcloud projects describe "$PROJECT" >/dev/null 2>&1; then
  echo "  ya existe: se reutiliza"
else
  run gcloud projects create "$PROJECT" --name="ARSO $LOGIN"
fi

echo "[2/6] Facturación"
if [[ -n "$BILLING" ]]; then
  run gcloud billing projects link "$PROJECT" --billing-account="$BILLING"
else
  echo "  omitido (sin --billing)"
fi

echo "[3/6] IAM (profesor Owner)"
if [[ -n "$PROFESOR" ]]; then
  if ! run gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="user:$PROFESOR" --role="$PROFESOR_ROLE" --condition=None; then
    echo "  AVISO: no se pudo asignar $PROFESOR_ROLE a $PROFESOR."
    echo "         En cuentas personales Google exige invitar al Owner desde la consola"
    echo "         (IAM -> Grant access -> rol Owner -> Invitar) o usar un rol inferior."
  fi
else
  echo "  omitido (sin --profesor)"
fi

echo "[4/6] APIs"
IFS=',' read -r -a API_LIST <<< "$APIS"
run gcloud services enable "${API_LIST[@]}" --project="$PROJECT"

echo "[5/6] SSH y firewall"
if [[ -f "$SSH_KEY.pub" ]]; then
  run gcloud compute project-info add-metadata \
    --project="$PROJECT" \
    --metadata="ssh-keys=${LOGIN}:$(cat "$SSH_KEY.pub"),enable-oslogin=FALSE"
else
  echo "  AVISO: no existe $SSH_KEY.pub (se omite la clave)"
fi

MYIP="$(curl -fsS --max-time 5 https://ifconfig.me 2>/dev/null || true)"
if [[ -n "$MYIP" ]]; then
  # Solo si la regla por defecto existe; si no, no hacemos nada.
  if gcloud compute firewall-rules describe default-allow-ssh --project="$PROJECT" >/dev/null 2>&1; then
    run gcloud compute firewall-rules update default-allow-ssh --project="$PROJECT" \
      --source-ranges="${MYIP}/32"
  fi
else
  echo "  AVISO: no se pudo detectar tu IP pública; revisa el firewall a mano"
fi

echo "[6/6] Presupuesto"
if [[ "$WITH_BUDGET" == "1" && -n "$BILLING" ]]; then
  run gcloud billing budgets create --billing-account="$BILLING" \
    --display-name="presupuesto-$LOGIN" --budget-amount="$BUDGET_AMOUNT" \
    --threshold-rule=percent=0.5 --threshold-rule=percent=0.9 --threshold-rule=percent=1.0 \
    --filter-projects="projects/$PROJECT"
else
  echo "  omitido (usa --with-budget para crearlo por CLI)"
fi

echo
if [[ "$APPLY" == "0" ]]; then
  echo "Dry-run terminado. Nada se ha modificado."
  echo "Revisa los comandos y repite con --apply."
  exit 0
fi

echo "Verificación (solo lectura):"
gcloud projects describe "$PROJECT" --format="value(projectId,lifecycleState)"
gcloud billing projects describe "$PROJECT" --format="value(billingEnabled)"
gcloud services list --enabled --project="$PROJECT" --format="value(config.name)" | sort | head -20
if [[ -n "$PROFESOR" ]]; then
  gcloud projects get-iam-policy "$PROJECT" \
    --flatten="bindings[].members" \
    --filter="bindings.members:$PROFESOR" \
    --format="value(bindings.role)"
fi
echo
echo "Siguiente paso: cd ../Evaluador && set -a; source perfil.env; set +a; ./evaluar.sh proyecto"
