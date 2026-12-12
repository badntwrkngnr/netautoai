output "vm_id" {
  value = proxmox_virtual_environment_container.container.vm_id
}

output "ipv4_addresses" {
  description = "IPv4 addresses per network interface"
  value       = proxmox_virtual_environment_container.container.ipv4
}
