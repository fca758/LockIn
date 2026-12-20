variable "project_id" {
  description = "Proyecto de GCP (se puede sacar del metadato del proyecto)"
  type        = string
}

variable "region" {
  description = "Región (Free Tier: us-central1, us-east1 o us-west1)"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "Zona. Todo en la misma para no pagar tráfico inter-zona"
  type        = string
  default     = "us-central1-a"
}

variable "node_count" {
  description = "Nº de nodos: 4 = nodo1 (manager) + nodo2..nodo4 (3 workers), como pide el apartado 7"
  type        = number
  default     = 4

  validation {
    condition     = var.node_count >= 2 && var.node_count <= 5
    error_message = "Usa entre 2 y 5 nodos para no salir del Free Tier."
  }
}

variable "machine_type" {
  description = "Tipo de máquina (e2-micro = Free Tier)"
  type        = string
  default     = "e2-micro"
}

variable "image" {
  description = "Imagen de arranque (familia, siempre la última 24.04 LTS)"
  type        = string
  default     = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
}

variable "disk_size_gb" {
  description = "Tamaño del disco de arranque"
  type        = number
  default     = 10
}

variable "network" {
  description = "Red donde se conectan los nodos (la del enunciado)"
  type        = string
  default     = "default"
}

variable "ssh_user" {
  description = "Usuario que crea el guest agent de GCP a partir del metadato ssh-keys"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "Clave pública .pem.pub (formato OpenSSH) que se autoriza en los nodos"
  type        = string
  default     = "~/.ssh/usuario-ubuntu-ga110.pem.pub"
}

variable "tags" {
  description = "Etiquetas de red: ssh-ga110 (SSH) y web-ga110 (regla allow-web-ga110)"
  type        = list(string)
  default     = ["ssh-ga110", "web-ga110"]
}
