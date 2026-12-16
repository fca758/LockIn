#!/bin/bash
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: habilitar_ssh_por_contrasena.sh <nombre_maquina> [zona] [usuario]

Habilita acceso SSH por contraseña en una VM de Linux (GCP).
- Si no indicas zona, se autodetecta por el nombre de la VM.
- La contraseña se pide por prompt (no se pasa por argumentos).

Variables opcionales:
  PROJECT   Proyecto GCP (por defecto: fca758)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" || $# -lt 1 ]]; then
  usage
  exit $(( $# < 1 ? 1 : 0 ))
fi

NOMBRE="$1"
ZONA="${2:-}"
USUARIO="${3:-ubuntu}"
PROJECT="${PROJECT:-fca758}"

if [[ -z "$ZONA" ]]; then
  ZONA="$(gcloud compute instances list --project="$PROJECT" --filter="name=($NOMBRE)" --format="value(zone.basename())" | head -n1 | tr -d '\r')"
fi
if [[ -z "$ZONA" ]]; then
  echo "[habilitar_ssh_por_contrasena] No se encontró la VM '$NOMBRE' en el proyecto $PROJECT." >&2
  exit 2
fi

read -rsp "Contraseña nueva para ${USUARIO}@${NOMBRE}: " PASS1
echo
read -rsp "Repite la contraseña: " PASS2
echo
if [[ "$PASS1" != "$PASS2" ]]; then
  echo "[habilitar_ssh_por_contrasena] Las contraseñas no coinciden." >&2
  exit 1
fi
if [[ -z "$PASS1" ]]; then
  echo "[habilitar_ssh_por_contrasena] La contraseña no puede estar vacía." >&2
  exit 1
fi

PASS_B64="$(printf '%s' "$PASS1" | base64 | tr -d '\n')"

echo "[habilitar_ssh_por_contrasena] Configurando SSH por contraseña en $NOMBRE (zona $ZONA, proyecto $PROJECT, usuario $USUARIO)..."
gcloud compute ssh "$USUARIO@$NOMBRE" --zone="$ZONA" --project="$PROJECT" --command "
set -euo pipefail
PASS=\$(printf '%s' '$PASS_B64' | base64 -d)
echo '$USUARIO:'\"\$PASS\" | sudo chpasswd
sudo sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?KbdInteractiveAuthentication.*/KbdInteractiveAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?ChallengeResponseAuthentication.*/ChallengeResponseAuthentication yes/' /etc/ssh/sshd_config
for f in /etc/ssh/sshd_config.d/*.conf; do [ -f \"\$f\" ] && sudo sed -i 's/^PasswordAuthentication.*/PasswordAuthentication yes/' \"\$f\"; done
sudo systemctl restart ssh 2>/dev/null || sudo systemctl restart sshd
echo '[remote] SSH por contraseña habilitado.'
"

echo "[habilitar_ssh_por_contrasena] Hecho. Prueba: ssh ${USUARIO}@<IP_EXTERNA>"
echo "[habilitar_ssh_por_contrasena] Nota: la regla de firewall debe permitir tcp:22 hacia la VM."
