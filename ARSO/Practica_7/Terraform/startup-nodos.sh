#!/bin/bash
# =====================================================================
# Práctica 7 ARSO — startup script de los nodos del clúster.
# Lo ejecuta Terraform (metadata_startup_script) en CADA arranque,
# por eso es idempotente: si Docker ya está instalado, no hace nada.
# =====================================================================
set -euo pipefail

if ! command -v docker >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive

  apt-get update -y
  apt-get install -y docker.io docker-compose-v2 fuse3 curl || \
    apt-get install -y docker.io fuse3 curl

  systemctl enable --now docker
  usermod -aG docker ubuntu || true

  # docker-compose clásico -> plugin moderno (el enunciado usa docker-compose)
  if ! command -v docker-compose >/dev/null 2>&1; then
    printf '#!/bin/sh\nexec docker compose "$@"\n' > /usr/local/bin/docker-compose
    chmod 0755 /usr/local/bin/docker-compose
  fi

  apt-get -y autoremove && apt-get -y clean
fi

# 1 GB de swap: las réplicas y el stack en 1 GB de RAM
if [ ! -f /swapfile ]; then
  fallocate -l 1G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=1024
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
