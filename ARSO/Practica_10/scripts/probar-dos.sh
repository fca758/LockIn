#!/usr/bin/env bash
# ============================================================================
# probar-dos.sh — lanza el ataque DoS de laboratorio del apartado 11
# ============================================================================
# Ejecutar DENTRO de la MV terraform-ga110:
#
#   ./probar-dos.sh <IP_INTERNA_DE_UN_NODO> [n_peticiones] [concurrencia]
#
# Ejemplo (el del enunciado):
#   ./probar-dos.sh 10.128.0.5 10000 500
#
# El NodePort 30080 está abierto a 10.128.0.0/9 por la regla
# default-allow-internal, así que la MV alcanza el Apache sin abrir firewall.
# ============================================================================
set -euo pipefail

NODO_IP="${1:-}"
N="${2:-10000}"
C="${3:-500}"
PUERTO="${PUERTO:-30080}"

if [[ -z "${NODO_IP}" ]]; then
  echo "Uso: $0 <IP_INTERNA_NODO> [n_peticiones] [concurrencia]" >&2
  echo "Ej.: $0 10.128.0.5 10000 500" >&2
  exit 1
fi

URL="http://${NODO_IP}:${PUERTO}/"

# 'ab' abre muchas conexiones en paralelo: sin subir el límite falla con
# "socket: Too many open files".
ulimit -n 8192 || echo "[!] No se pudo subir ulimit -n (se continúa igualmente)"

echo "==> Objetivo: ${URL}"
echo "==> Peticiones: ${N} · Concurrencia: ${C}"
echo "==> Inicio: $(date -Is)"
echo

ab -n "${N}" -c "${C}" "${URL}" | tee "/tmp/ab-ga110-$(date +%Y%m%d-%H%M%S).txt"

echo
echo "==> Fin: $(date -Is)"
echo "==> Espera 1-3 minutos y comprueba la alerta en Kibana y el correo."
