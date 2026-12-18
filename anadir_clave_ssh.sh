#!/bin/bash
set -euo pipefail
usage(){ cat <<'EOF'
Uso: anadir_clave_ssh.sh <nombre_maquina> <usuario> <clave_pub|ruta_pub> [zona]
Añade una clave SSH pública a los metadatos ssh-keys de la VM.
  clave_pub  Ruta a fichero .pub o la clave pública en texto.
EOF
}
[[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 3 ]] && { usage; exit $(( $#<3?1:0 )); }
NOMBRE="$1"; USUARIO="$2"; CLAVE="$3"; ZONA="${4:-}"
if [[ -f "$CLAVE" ]]; then
  CLAVE="$(cat "$CLAVE")"
fi
CLAVE="$(printf '%s' "$CLAVE" | tr -d '\r' | sed '/^$/d')"
[[ -z "$CLAVE" ]] && { echo "[anadir_clave_ssh] Clave vacía." >&2; exit 1; }
[[ -z "$ZONA" ]] && ZONA="$(gcloud compute instances list --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
[[ -z "$ZONA" ]] && { echo "[anadir_clave_ssh] VM '$NOMBRE' no encontrada." >&2; exit 2; }
ENTRY="$USUARIO:$CLAVE"
ACTUAL="$(gcloud compute instances describe "$NOMBRE" --zone="$ZONA" --format="get(metadata.items.ssh-keys)" 2>/dev/null || true)"
ACTUAL="$(printf '%s' "$ACTUAL" | tr -d '\r')"
if printf '%s\n' "$ACTUAL" | grep -Fqx "$ENTRY"; then
  echo "[anadir_clave_ssh] La clave ya existe en $NOMBRE."
  exit 0
fi
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
if [[ -n "$ACTUAL" ]]; then
  printf '%s\n%s\n' "$ACTUAL" "$ENTRY" > "$TMP"
else
  printf '%s\n' "$ENTRY" > "$TMP"
fi
gcloud compute instances add-metadata "$NOMBRE" --zone="$ZONA" --metadata-from-file "ssh-keys=$TMP" --quiet
echo "[anadir_clave_ssh] Clave añadida a $USUARIO@$NOMBRE ($ZONA)."
