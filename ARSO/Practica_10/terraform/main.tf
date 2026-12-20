# Clúster GKE Standard zonal: la modalidad cubierta por el crédito free tier.
# Una sola zona (us-central1-a) y un único node pool con autoescalado 1-5.
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.zone
  project  = var.project_id

  # Necesario para que "terraform destroy" funcione sin tocar la consola.
  deletion_protection = false

  # Quitamos el node pool por defecto y creamos el nuestro con 5 nodos.
  remove_default_node_pool = true
  initial_node_count       = 1

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {}

  # Sin release_channel: el clúster se queda en la versión estática con la que
  # se crea y no se autoactualiza durante los días que dura la práctica.
}

resource "google_container_node_pool" "primary_nodes" {
  name       = "default-pool"
  cluster    = google_container_cluster.primary.name
  location   = var.zone
  project    = var.project_id
  # initial_node_count (no node_count): con autoscaling habilitado, node_count
  # no debe usarse; initial_node_count fija cuántos nodos se crean al principio.
  initial_node_count = var.node_count

  autoscaling {
    min_node_count = var.min_nodes
    max_node_count = var.max_nodes
  }

  management {
    auto_repair = true
    # Durante la semana de la práctica no queremos que GKE actualice los nodos
    # a mitad de una grabación (forzaría un drain y recrearía MVs).
    auto_upgrade = false
  }

  node_config {
    machine_type = var.machine_type
    disk_size_gb = var.disk_size_gb
    disk_type    = "pd-standard" # lo más barato
    image_type   = "UBUNTU_CONTAINERD" # Ubuntu: permite apt/Ansible (COS no)

    service_account = var.node_service_account
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    labels = {
      entorno  = "arso"
      practica = "10"
    }

    metadata = {
      disable-legacy-endpoints = "true"
      # Aseguramos que las claves SSH del proyecto llegan a los nodos y que
      # OS Login no las bloquea (Ansible entra como usuario "ansible").
      block-project-ssh-keys = "false"
    }
  }
}
