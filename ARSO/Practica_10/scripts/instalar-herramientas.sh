#!/usr/bin/env bash
# ============================================================================
# instalar-herramientas.sh — prepara la MV terraform-ga110 (apartado 3)
# ============================================================================
# Ejecutar DENTRO de la MV, como usuario ga110:
#
#   scp -i ~/.ssh/ga110-ssh-key ~/ARSO/Practica_10/scripts/instalar-herramientas.sh \
#       ga110@<IP_PUBLICA>:/home/ga110/
#   ssh -i ~/.ssh/ga110-ssh-key ga110@<IP_PUBLICA>
#   chmod +x instalar-herramientas.sh && ./instalar-herramientas.sh
#
# Instala: Terraform, google-cloud-cli, Ansible, Apache Bench (ab), jq, git.
# ============================================================================
set -euo pipefail

echo "==> Actualizando índices de paquetes"
sudo apt-get update -y

echo "==> Paquetes base"
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  curl gnupg lsb-release ca-certificates unzip jq git \
  apache2-utils openssh-client ansible

echo "==> Repositorio oficial de HashiCorp"
curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
. /etc/os-release
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com ${VERSION_CODENAME} main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null

echo "==> Repositorio del SDK de Google Cloud (gcloud en la MV)"
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
  | sudo gpg --dearmor --yes -o /usr/share/keyrings/cloud.google.gpg
echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
  | sudo tee /etc/apt/sources.list.d/google-cloud-sdk.list >/dev/null

echo "==> Instalando Terraform y google-cloud-cli"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y terraform google-cloud-cli

echo "==> Versiones instaladas"
echo -n "terraform : "; terraform version | head -1
echo -n "gcloud    : "; gcloud version 2>/dev/null | head -1
echo -n "ansible   : "; ansible --version | head -1
echo -n "ab        : "; ab -V 2>&1 | head -1
echo -n "jq        : "; jq --version
echo
echo "OK. Siguiente paso: copiar terraform/ y ansible/ a /home/ga110/ y crear terraform.tfvars."
