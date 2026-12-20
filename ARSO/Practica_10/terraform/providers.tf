terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

# No se ponen credenciales: la MV terraform-ga110 usa su service account
# (tf-ga110) a través del metadata server de GCP.
provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}
