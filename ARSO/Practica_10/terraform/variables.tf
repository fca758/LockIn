variable "project_id" {
  description = "ID del proyecto de GCP"
  type        = string
}

variable "region" {
  description = "Región más barata con free tier de e2-micro"
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "Única zona de disponibilidad del clúster"
  type        = string
  default     = "us-central1-a"
}

variable "cluster_name" {
  description = "Nombre del clúster (login = ga110)"
  type        = string
  default     = "ga110-cluster"
}

variable "node_count" {
  description = "Número inicial de MVs del node pool"
  type        = number
  default     = 5
}

variable "min_nodes" {
  description = "Mínimo del autoescalado"
  type        = number
  default     = 1
}

variable "max_nodes" {
  description = "Máximo del autoescalado"
  type        = number
  default     = 5
}

variable "machine_type" {
  description = "e2-small es el mínimo viable en GKE (e2-micro tiene 1 GB y provoca MemoryPressure)"
  type        = string
  default     = "e2-small"
}

variable "disk_size_gb" {
  description = "GKE exige más de 15 GB; 16 GB es el mínimo real (el enunciado dice 10 GB)"
  type        = number
  default     = 16
}

variable "node_service_account" {
  description = "SA de los nodos GKE, con roles/container.defaultNodeServiceAccount"
  type        = string
}
