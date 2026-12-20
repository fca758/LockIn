locals {
  # Lee la clave pública en formato OpenSSH (ssh-rsa AAAA...).
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))

  # nodo1-ga110 ... nodoN-ga110
  nombres = [for i in range(var.node_count) : "nodo${i + 1}-ga110"]
}

resource "google_compute_instance" "nodo" {
  count = var.node_count

  name         = local.nombres[count.index]
  machine_type = var.machine_type
  zone         = var.zone
  tags         = var.tags

  # Imprescindible para que "terraform destroy" funcione sin tocar la consola.
  deletion_protection       = false
  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = var.image
      size  = var.disk_size_gb
      type  = "pd-standard" # lo más barato (0,04 $/GB-mes)
    }
  }

  network_interface {
    network = var.network

    # Bloque vacío = IP externa EFÍMERA (0 € y suficiente para SSH).
    access_config {}
  }

  # Mecanismo de GCP: el guest agent crea el usuario "ubuntu" con sudo
  # a partir de esta pareja de claves (usuario:clave, todo en una línea).
  metadata = {
    ssh-keys = "${var.ssh_user}:${local.ssh_public_key}"
  }

  # Instala Docker en cada arranque (es idempotente: si ya está, no hace nada).
  metadata_startup_script = file("${path.module}/startup-nodos.sh")

  labels = {
    practica = "p7-arso"
    login    = "ga110"
  }
}
