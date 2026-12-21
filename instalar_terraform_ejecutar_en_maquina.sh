#!/bin/bash
set -euo pipefail

echo "Actualizando paquetes e instalando dependencias..."
sudo apt-get update -y
sudo apt-get install -y gnupg software-properties-common curl wget

echo "Añadiendo la clave GPG oficial de HashiCorp..."
wget -O- https://apt.releases.hashicorp.com/gpg | \
  gpg --dearmor | \
  sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null

echo "Añadiendo el repositorio de HashiCorp (usando 'noble' para compatibilidad)..."
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com noble main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list

echo "Instalando Terraform..."
sudo apt-get update -y
sudo apt-get install -y terraform

echo "Verificando la instalación..."
terraform -v
