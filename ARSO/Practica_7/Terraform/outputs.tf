output "nodos" {
  description = "Nombre, IP interna y IP externa de cada nodo"
  value = {
    for i, vm in google_compute_instance.nodo :
    vm.name => {
      interna = vm.network_interface[0].network_ip
      externa = vm.network_interface[0].access_config[0].nat_ip
    }
  }
}

output "comandos_ssh" {
  description = "Comando SSH listo para cada nodo (pégalo tal cual)"
  value = [
    for vm in google_compute_instance.nodo :
    "ssh -i ~/.ssh/usuario-ubuntu-ga110.pem ${var.ssh_user}@${vm.network_interface[0].access_config[0].nat_ip}"
  ]
}

output "manager" {
  description = "IP interna del nodo manager (para el docker swarm init)"
  value       = "nodo1-ga110 = ${google_compute_instance.nodo[0].network_interface[0].network_ip}"
}

output "workers" {
  description = "IPs internas de los workers"
  value = [
    for vm in slice(google_compute_instance.nodo, 1, var.node_count) :
    vm.network_interface[0].network_ip
  ]
}
