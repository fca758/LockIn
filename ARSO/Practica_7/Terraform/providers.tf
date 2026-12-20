terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

# Sin credenciales explícitas: Terraform se autentica con la cuenta de
# servicio de la MV docker-ga110 a través del servidor de metadatos
# (por eso la instancia se creó con --scopes=cloud-platform).
provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}
