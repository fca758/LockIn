output "cluster_name" {
  description = "Nombre del clúster"
  value       = google_container_cluster.primary.name
}

output "cluster_zone" {
  description = "Zona del clúster"
  value       = google_container_cluster.primary.location
}

output "cluster_endpoint" {
  description = "Endpoint del API server"
  value       = google_container_cluster.primary.endpoint
  sensitive   = true
}

output "node_pool" {
  description = "Nombre del node pool"
  value       = google_container_node_pool.primary_nodes.name
}

output "comando_nodos" {
  description = "Comando para listar las MVs del clúster (lo usa el inventario de Ansible)"
  value       = "gcloud compute instances list --filter='name:gke-${var.cluster_name}' --format='table(name,networkInterfaces[0].networkIP,networkInterfaces[0].accessConfigs[0].natIP)'"
}
