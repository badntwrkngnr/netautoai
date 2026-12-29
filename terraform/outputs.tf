output "manager_vm_ipv4_addresses" {
  description = "IPv4 addresses per network interface for the manager LXC"
  value       = module.manager_lxc.ipv4_addresses
}

output "manager_vm_id" {
  description = "Proxmox CT ID of the manager LXC"
  value       = module.manager_lxc.vm_id
}

output "netops_vm_ipv4_addresses" {
  description = "IPv4 addresses per network interface for the NetOps LXC"
  value       = module.netops_lxc.ipv4_addresses
}

output "netops_vm_id" {
  description = "Proxmox CT ID of the NetOps LXC"
  value       = module.netops_lxc.vm_id
}
